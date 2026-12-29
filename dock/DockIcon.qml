import QtQuick
import QtQuick.Effects
import Quickshell

// One dock cell: app, trash, or the settings glyph. The icon is rasterized
// above its on-screen size and drawn with mipmaps so magnification stays smooth.
Item {
    id: root

    property var dockView: null
    property string appId: ""
    property string kind: ""
    property string slotKind: ""
    readonly property int baseIconSize: dockView ? dockView.iconSize : Config.iconSize
    property int cellHeight: baseIconSize + 12
    property bool enter: false
    property bool leaving: false
    property bool gated: true
    property bool lifeReady: false
    property real presence: 1
    property real presenceGoal: 1
    property bool settling: false
    property bool magnifying: false

    readonly property string edge: dockView ? dockView.edge : "bottom"
    readonly property bool vertical: dockView ? dockView.vertical : false
    readonly property bool isManualSep: root.slotKind === "pin" && Config.isSeparator(root.appId)
    readonly property bool isGroup: root.slotKind === "pin" && Config.isGroup(root.appId)
    readonly property bool isApp: root.kind === "" && !root.isManualSep && !root.isGroup
    readonly property var groupMembers: {
        Config.appGroups;
        return root.isGroup ? Config.groupApps(root.appId) : [];
    }
    readonly property bool mergeTarget: !!dockView && root.slotKind === "pin" && dockView.mergeIndex >= 0
        && dockView.mergeIndex === root.index && !root.dragging
    readonly property bool mergeSource: !!dockView && root.dragging && dockView.mergeIndex >= 0
    readonly property real slotRest: root.isManualSep ? 20 : (root.baseIconSize + Config.iconSpacing)
    readonly property real restWidth: slotRest * presence
    readonly property real mainSize: (Config.magnifyStyle === "sine" ? (slotRest * shown) : (slotRest + root.baseIconSize * Math.max(0, shown - 1))) * presence
    width: vertical ? cellHeight : mainSize
    height: vertical ? mainSize : cellHeight
    opacity: presence < 0.001 ? 0 : Math.min(1, presence * 1.35)

    function retarget() {
        presenceGoal = (gated && !leaving) ? 1 : 0;
    }

    function trackSettle() {
        const moving = Math.abs(presence - presenceGoal) > 0.0015;
        if (moving === settling)
            return;
        settling = moving;
        if (dockView)
            dockView.settlingSlots = Math.max(0, dockView.settlingSlots + (moving ? 1 : -1));
    }

    function trackMagnify() {
        const moving = Math.abs(shown - mag) > 0.002 || (Config.magnifyStyle === "spring" && Math.abs(shownVel) > 0.005);
        if (moving === magnifying)
            return;
        magnifying = moving;
        if (dockView)
            dockView.magnifyingSlots = Math.max(0, dockView.magnifyingSlots + (moving ? 1 : -1));
    }

    onEnterChanged: {
        if (lifeReady || !enter)
            return;
        presence = 0;
        presenceGoal = 0;
    }
    onLeavingChanged: if (lifeReady) retarget()
    onGatedChanged: if (lifeReady) retarget()
    onPresenceGoalChanged: trackSettle()

    Component.onCompleted: {
        if (enter) {
            presence = 0;
            presenceGoal = 0;
            lifeReady = true;
            Qt.callLater(retarget);
        } else {
            const open = gated && !leaving;
            presence = open ? 1 : 0;
            presenceGoal = presence;
            lifeReady = true;
        }
        schedulePublish();
    }

    Component.onDestruction: {
        if (dockView) {
            if (settling)
                dockView.settlingSlots = Math.max(0, dockView.settlingSlots - 1);
            if (magnifying)
                dockView.magnifyingSlots = Math.max(0, dockView.magnifyingSlots - 1);
            if (dockView.hoverCandidate === root)
                dockView.hoverCandidate = null;
            if (dockView.tipIcon === root)
                dockView.tipIcon = null;
        }
    }

    // Width, fade and scale share one ease so neighbors slide as the icon arrives or leaves.
    FrameAnimation {
        running: Math.abs(root.presence - root.presenceGoal) > 0.001
        onTriggered: {
            const dt = frameTime > 0 ? frameTime : 0.016;
            const a = 1 - Math.exp(-dt / 0.11);
            const goal = root.presenceGoal;
            let next = root.presence + (goal - root.presence) * a;
            if (Math.abs(next - goal) < 0.001)
                next = goal;
            root.presence = next;
            root.trackSettle();
            if (next === 0 && root.leaving && root.slotKind !== "" && root.dockView)
                root.dockView.releaseSlot(root.slotKind, root.appId);
        }
    }

    readonly property real restCenter: {
        Favorites.resolvedIds;
        Tasks.structureRevision;
        Widgets.enabledIds;
        Config.showTrash;
        Config.showLauncher;
        Config.folders;
        root.baseIconSize;
        Config.iconSpacing;
        if (dockView)
            dockView.layoutTick;
        const sibs = parent ? parent.children : [];
        let left = (parent && parent.restBaseOffset !== undefined) ? parent.restBaseOffset : 0;
        for (let i = 0; i < sibs.length; i++) {
            const s = sibs[i];
            if (s === root)
                return left + restWidth / 2;
            if (!s || !s.visible)
                continue;
            const span = root.vertical ? s.height : s.width;
            if (!(span > 0))
                continue;
            left += s.restWidth !== undefined ? s.restWidth : span;
        }
        return left + restWidth / 2;
    }

    readonly property var entry: {
        DesktopEntries.applications.values.length;
        Favorites.resolvedIds;
        Tasks.structureRevision;
        if (!root.isApp)
            return null;
        return Favorites.lookup(root.appId) || Tasks.resolveEntry(root.appId);
    }
    readonly property string taskKey: root.isApp ? Tasks.key(root.appId) : ""
    readonly property int windows: {
        if (root.isApp)
            return Tasks.windowCountFor(root.taskKey, dockView ? dockView.screen : null);
        if (!root.isGroup)
            return 0;
        Tasks.revision;
        let n = 0;
        for (let i = 0; i < root.groupMembers.length; i++)
            n += Tasks.windowCountFor(Tasks.key(root.groupMembers[i]), dockView ? dockView.screen : null);
        return n;
    }
    readonly property bool active: {
        if (root.isApp)
            return Tasks.isActiveFor(root.taskKey, dockView ? dockView.screen : null);
        if (!root.isGroup)
            return false;
        Tasks.revision;
        for (let i = 0; i < root.groupMembers.length; i++) {
            if (Tasks.isActiveFor(Tasks.key(root.groupMembers[i]), dockView ? dockView.screen : null))
                return true;
        }
        return false;
    }
    readonly property int badgeCount: {
        Badges.revision;
        return root.isApp ? Badges.countFor(root.taskKey) : 0;
    }
    readonly property real badgeProgress: {
        Badges.revision;
        return root.isApp ? Badges.progressFor(root.taskKey) : -1;
    }
    readonly property bool badgeUrgent: {
        Badges.revision;
        return root.isApp && Badges.urgentFor(root.taskKey);
    }
    readonly property bool demanding: (root.isApp && Tasks.isDemanding(root.taskKey, dockView ? dockView.screen : null)) || root.badgeUrgent
    readonly property real mag: (root.isManualSep || !dockView) ? 1 : dockView.scaleForRest(restCenter, slotRest)
    readonly property point iconEdgePoint: {
        if (root.edge === "top")
            return Qt.point(root.width / 2, iconBox.y + iconBox.height * iconBox.scale);
        if (root.edge === "left")
            return Qt.point(iconBox.x + iconBox.width * iconBox.scale, root.height / 2);
        if (root.edge === "right")
            return Qt.point(iconBox.x - iconBox.width * (iconBox.scale - 1), root.height / 2);
        return Qt.point(root.width / 2, iconBox.y - iconBox.height * (iconBox.scale - 1));
    }
    readonly property string folderName: {
        if (root.kind !== "folder")
            return "";
        if (root.appId === "/")
            return "/";
        const slash = root.appId.lastIndexOf("/");
        return slash >= 0 ? root.appId.slice(slash + 1) : root.appId;
    }
    readonly property string tipText: {
        if (root.isManualSep)
            return "";
        if (root.kind === "launcher")
            return "应用启动器";
        if (root.kind === "folder")
            return root.folderName;
        if (root.kind === "trash")
            return TrashBin.count > 0 ? ("废纸篓 · " + TrashBin.count) : "废纸篓";
        if (root.kind === "settings")
            return "设置";
        if (root.isGroup)
            return Config.groupName(root.appId) + " · " + root.groupMembers.length;
        if (root.entry && root.entry.name)
            return root.entry.name;
        return root.appId;
    }
    readonly property real iconTop: iconEdgePoint.y

    property real shown: 1
    property real shownVel: 0
    property real pressScale: 1
    property real dragDx: 0
    property real dragDy: 0
    property bool dragOutArmed: false
    readonly property bool dropHot: !!root.dockView && root.dockView.dropTargetIcon === root
    property bool dragging: false
    property bool suppressTap: false
    property real bounce: 0
    property bool launching: false
    property int attempt: 0
    property string sourceKey: ""
    property double lastWheelMs: 0
    property real shiftX: (root.dragging || !root.dockView || (root.slotKind !== "pin" && root.slotKind !== "folder"))
        ? 0
        : root.dockView.dragShiftFor(root.index, root.slotKind)
    Behavior on shiftX { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

    readonly property var sources: {
        if (root.kind === "settings" || root.kind === "launcher" || root.isManualSep || root.isGroup)
            return [];
        if (root.kind === "folder") {
            const lower = root.folderName.toLowerCase();
            let iconName = "folder";
            if (lower === "downloads" || root.folderName === "下载")
                iconName = "folder-downloads";
            else if (lower === "desktop" || root.folderName === "桌面")
                iconName = "user-desktop";
            else if (lower === "documents" || root.folderName === "文档")
                iconName = "folder-documents";
            else if (lower === "pictures" || root.folderName === "图片")
                iconName = "folder-pictures";
            return Icons.named([iconName, "folder"]);
        }
        if (root.kind === "trash")
            return Icons.named([TrashBin.isEmpty ? "user-trash" : "user-trash-full", "user-trash", "trash-empty"]);
        return Icons.forEntry(root.entry);
    }
    readonly property string src: attempt < sources.length ? sources[attempt] : ""
    readonly property int sourcePx: Math.max(1, Math.ceil(root.baseIconSize * (Config.hoverMagnify ? Math.max(1.2, Config.hoverScale) : 1.0) * Screen.devicePixelRatio))

    onSourcesChanged: {
        const key = sources.join("|");
        if (key === sourceKey)
            return;
        sourceKey = key;
        attempt = 0;
    }

    onWindowsChanged: {
        if (windows > 0) {
            launching = false;
            schedulePublish();
        }
    }

    onXChanged: if (!magnifying) schedulePublish()
    onYChanged: if (!magnifying) schedulePublish()
    onWidthChanged: if (!magnifying) schedulePublish()
    onHeightChanged: if (!magnifying) schedulePublish()
    onMagnifyingChanged: if (!magnifying) schedulePublish()
    onSettlingChanged: if (!settling) schedulePublish()
    onDraggingChanged: if (!dragging) schedulePublish()

    function publishGeometryNow() {
        if (!root.isApp || root.windows <= 0 || root.leaving || root.dragging
                || !root.dockView || !root.visible
                || iconBox.width < 4 || iconBox.height < 4)
            return;
        Tasks.publishGeometry(root.taskKey, iconBox, root.dockView.screen);
    }

    function schedulePublish() {
        if (!root.isApp || root.windows <= 0 || root.leaving || root.dragging || !root.dockView)
            return;
        publishTimer.restart();
    }

    Timer {
        id: publishTimer
        interval: 80
        repeat: false
        onTriggered: root.publishGeometryNow()
    }

    Connections {
        target: Tasks
        enabled: root.isApp && root.windows > 0
        function onRevisionChanged() { root.schedulePublish(); }
    }

    Connections {
        target: root.dockView
        enabled: root.isApp && root.windows > 0
        function onPlateLeftChanged() { root.schedulePublish(); }
        function onPlateTopChanged() { root.schedulePublish(); }
        function onScrollChanged() { root.schedulePublish(); }
        function onEdgeChanged() { root.schedulePublish(); }
    }

    onMagChanged: {
        if (Config.magnifyStyle === "sine") {
            shown = mag;
            shownVel = 0;
            trackMagnify();
            return;
        }
        trackMagnify();
    }

    Connections {
        target: Config
        function onMagnifyStyleChanged() {
            root.shownVel = 0;
            root.shown = root.mag;
            root.trackMagnify();
        }
    }

    // Short follow so sizes don't pop, while the wave itself stays on the cursor.
    FrameAnimation {
        running: Config.magnifyStyle !== "sine"
            && (Math.abs(root.shown - root.mag) > 0.002 || (Config.magnifyStyle === "spring" && Math.abs(root.shownVel) > 0.005))
        onTriggered: {
            const dt = Math.min(1 / 30, frameTime > 0 ? frameTime : 0.016);
            const goal = root.mag;
            if (Config.magnifyStyle === "spring") {
                const force = -360 * (root.shown - goal) - 24 * root.shownVel;
                const nextVel = root.shownVel + force * dt;
                const nextVal = Math.max(0.85, root.shown + nextVel * dt);
                if (Math.abs(nextVel) < 0.004 && Math.abs(nextVal - goal) < 0.002) {
                    root.shown = goal;
                    root.shownVel = 0;
                } else {
                    root.shownVel = nextVel;
                    root.shown = nextVal;
                }
            } else {
                const a = 1 - Math.exp(-dt / 0.045);
                const next = root.shown + (goal - root.shown) * a;
                root.shown = Math.abs(next - goal) < 0.0015 ? goal : next;
                root.shownVel = 0;
            }
            root.trackMagnify();
        }
    }
    Behavior on pressScale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

    function activate() {
        if (!dockView || isManualSep)
            return;
        if (isGroup) {
            dockView.openGroup(root);
            return;
        }
        if (kind === "launcher") {
            dockView.toggleLauncher();
            return;
        }
        if (kind === "folder") {
            dockView.openFolder(root);
            return;
        }
        if (kind === "settings") {
            dockView.toggleSettings();
            return;
        }
        if (kind === "trash") {
            dockView.dismissPopups();
            TrashBin.open();
            return;
        }
        if (windows > 1) {
            if (Config.multiWindow === "overview") {
                dockView.dismissPopups();
                dockView.showOverview(taskKey, dockView.screen);
            } else {
                dockView.openPreview(root, true);
            }
            return;
        }
        dockView.dismissPopups();
        if (windows > 0) {
            publishGeometryNow();
            Tasks.activate(taskKey);
            nudge.restart();
            return;
        }
        if (!entry || !entry.execute)
            return;
        if (Config.bounceOnLaunch)
            launchBounce.restart();
        launching = true;
        launchTimeout.restart();
        Config.recordLaunch(entry.id || root.appId);
        Launch.entry(entry);
    }

    Timer {
        interval: 2400
        repeat: true
        running: root.demanding && !root.launching && !root.dragging
        triggeredOnStart: true
        onTriggered: nudge.restart()
    }

    Timer {
        id: launchTimeout
        interval: 3500
        onTriggered: {
            root.launching = false;
            launchBounce.stop();
            root.bounce = 0;
        }
    }

    SequentialAnimation {
        id: launchBounce
        NumberAnimation { target: root; property: "bounce"; from: 0; to: 16; duration: 150; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "bounce"; from: 16; to: 0; duration: 170; easing.type: Easing.InQuad }
        NumberAnimation { target: root; property: "bounce"; from: 0; to: 7; duration: 110; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "bounce"; from: 7; to: 0; duration: 150; easing.type: Easing.OutBounce }
        onFinished: {
            if (root.launching)
                launchBounce.restart();
        }
    }

    SequentialAnimation {
        id: nudge
        NumberAnimation { target: root; property: "bounce"; from: 0; to: 8; duration: 90; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "bounce"; from: 8; to: 0; duration: 140; easing.type: Easing.OutCubic }
    }

    z: dragging ? 80 : Math.round(shown * 10)
    transform: Translate {
        x: root.vertical
            ? (root.dragging ? (root.edge === "left" ? Math.max(12, root.dragDx) : Math.min(-12, root.dragDx)) : 0)
            : (root.dragging ? root.dragDx : root.shiftX)
        y: root.vertical
            ? (root.dragging ? root.dragDy : root.shiftX)
            : (root.dragging ? (root.edge === "top" ? Math.max(12, root.dragDy) : Math.min(-12, root.dragDy)) : 0)
    }

    Item {
        id: iconBox
        width: root.baseIconSize * root.shown * root.presence
        height: root.baseIconSize * root.shown * root.presence
        readonly property real crossPad: (root.cellHeight - root.baseIconSize * root.presence) / 2
        x: {
            if (root.edge === "left")
                return crossPad + root.bounce;
            if (root.edge === "right")
                return root.width - crossPad - root.bounce - width;
            return (root.width - width) / 2;
        }
        y: {
            if (root.edge === "top")
                return crossPad + root.bounce;
            if (root.edge === "bottom")
                return root.height - crossPad - root.bounce - height;
            return (root.height - height) / 2;
        }
        transformOrigin: {
            if (root.edge === "top")
                return Item.Top;
            if (root.edge === "left")
                return Item.Left;
            if (root.edge === "right")
                return Item.Right;
            return Item.Bottom;
        }
        scale: root.pressScale * (root.dragOutArmed ? 0.78 : (root.mergeSource ? 0.82 : ((root.dropHot || root.mergeTarget) ? 1.14 : 1)))
        opacity: root.dragOutArmed ? 0.55 : (root.mergeSource ? 0.8 : 1.0)
        Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

        // Merge target halo: a folder-like tile grows behind the icon.
        Rectangle {
            visible: opacity > 0.01
            opacity: root.mergeTarget ? 1 : 0
            anchors.centerIn: parent
            width: parent.width * (root.mergeTarget ? 1.22 : 1.0)
            height: width
            radius: width * 0.26
            color: Theme.groupTile
            border.width: 1.5
            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.8)
            Behavior on opacity { NumberAnimation { duration: 140 } }
            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
        }

        // 3×3 group tile.
        Rectangle {
            id: groupTile
            visible: root.isGroup
            anchors.fill: parent
            radius: width * 0.24
            color: Theme.groupTile
            border.width: 1
            border.color: Theme.groupTileBorder

            Grid {
                id: groupGrid
                readonly property real pad: groupTile.width * 0.12
                readonly property real gap: groupTile.width * 0.05
                readonly property real cell: (groupTile.width - pad * 2 - gap * 2) / 3
                x: pad
                y: pad
                columns: 3
                rowSpacing: gap
                columnSpacing: gap
                Repeater {
                    model: root.groupMembers.slice(0, 9)
                    MiniAppIcon {
                        required property var modelData
                        width: groupGrid.cell
                        height: groupGrid.cell
                        appId: String(modelData)
                        pixel: Math.ceil(groupGrid.cell * 2 * Screen.devicePixelRatio)
                    }
                }
            }
        }

        Rectangle {
            id: md3Backdrop
            readonly property bool tileTarget: root.isApp || root.kind === "folder" || root.kind === "trash"
            readonly property bool showTile: Config.theme === "md3" && tileTarget && (root.active || root.windows > 0 || iconHover.hovered)
            visible: Config.theme === "md3" && tileTarget
            anchors.centerIn: parent
            width: parent.width + 6
            height: parent.height + 6
            radius: Math.max(12, width * 0.28)
            opacity: showTile ? 1 : 0
            color: root.active
                ? Theme.md3ActiveTile
                : (root.windows > 0 ? Theme.md3RunningTile : Theme.md3HoverTile)
            border.width: root.active ? 1.5 : 0
            border.color: root.active ? Theme.md3TileBorder : "transparent"

            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }

        Rectangle {
            visible: root.dropHot
            anchors.centerIn: parent
            width: parent.width + 8
            height: parent.height + 8
            radius: Math.max(10, width * 0.24)
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
            border.width: 2
            border.color: Theme.accent
        }

        Image {
            id: iconImage
            anchors.fill: parent
            visible: root.kind !== "settings" && root.kind !== "launcher" && !root.isManualSep && !shadowLoader.active
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: false
            cache: true
            asynchronous: false
            source: (root.kind !== "settings" && root.kind !== "launcher" && !root.isManualSep) ? root.src : ""
            sourceSize: Qt.size(root.sourcePx, root.sourcePx)
            onStatusChanged: {
                if (status === Image.Error && root.attempt + 1 < root.sources.length)
                    root.attempt++;
            }
        }

        Loader {
            id: shadowLoader
            anchors.fill: iconImage
            active: root.kind !== "settings" && root.kind !== "launcher" && !root.isManualSep
                && iconImage.status === Image.Ready
                && (iconHover.hovered || root.launching || root.dragging || root.shown > 1.04)
            sourceComponent: MultiEffect {
                anchors.fill: parent
                source: iconImage
                autoPaddingEnabled: true
                shadowEnabled: true
                shadowColor: Theme.glassLight ? "#42000000" : "#66000000"
                shadowHorizontalOffset: 0
                shadowVerticalOffset: 2
                shadowBlur: 0.35
                blurMax: 8
            }
        }

        // Manual separator line inside pinned area.
        Rectangle {
            visible: root.isManualSep
            anchors.centerIn: parent
            readonly property int sepLen: Math.round(Math.min(root.cellHeight * 0.55, 36))
            width: root.vertical ? sepLen : (root.dragging ? 2 : 1)
            height: root.vertical ? (root.dragging ? 2 : 1) : sepLen
            radius: 1
            color: root.dragging ? Theme.accent : Theme.separator
        }

        // Launcher: expressive tonal squircle with 2x2 geometric bento mark.
        Loader {
            active: root.kind === "launcher"
            visible: active
            anchors.centerIn: parent
            readonly property real tileSize: Math.max(20, Math.round(parent.width * 0.86))
            width: tileSize
            height: tileSize
            sourceComponent: Item {
                anchors.fill: parent

                Rectangle {
                    y: Math.max(1, parent.width * 0.035)
                    width: parent.width
                    height: parent.height
                    radius: parent.width * 0.32
                    color: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.13) : Qt.rgba(0, 0, 0, 0.36)
                }

                Rectangle {
                    id: launcherTile
                    anchors.fill: parent
                    radius: parent.width * 0.32
                    gradient: Gradient {
                        GradientStop {
                            position: 0.0
                            color: Theme.glassLight
                                ? Qt.tint("#FAFCFF", Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10))
                                : Qt.tint("#242A36", Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22))
                        }
                        GradientStop {
                            position: 1.0
                            color: Theme.glassLight
                                ? Qt.tint("#EEF3FA", Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20))
                                : Qt.tint("#171B24", Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14))
                        }
                    }
                    border.width: 1
                    border.color: Theme.glassLight
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20)
                        : Qt.rgba(1, 1, 1, 0.16)

                    Item {
                        anchors.centerIn: parent
                        readonly property real cell: Math.max(6, Math.round(launcherTile.width * 0.25))
                        readonly property real gap: Math.max(2, Math.round(launcherTile.width * 0.09))
                        width: cell * 2 + gap
                        height: cell * 2 + gap

                        // Top-left: solid primary-accent tile
                        Rectangle {
                            x: 0
                            y: 0
                            width: parent.cell
                            height: parent.cell
                            radius: parent.cell * 0.34
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.lighter(Theme.accent, 1.18) }
                                GradientStop { position: 1.0; color: Theme.accent }
                            }
                        }

                        // Top-right: circular luminous accent node
                        Rectangle {
                            x: parent.cell + parent.gap
                            y: 0
                            width: parent.cell
                            height: parent.cell
                            radius: parent.cell * 0.5
                            color: Theme.glassLight ? Qt.lighter(Theme.accent, 1.34) : Qt.lighter(Theme.accent, 1.28)
                            opacity: 0.92
                        }

                        // Bottom-left: high-contrast neutral ink tile
                        Rectangle {
                            x: 0
                            y: parent.cell + parent.gap
                            width: parent.cell
                            height: parent.cell
                            radius: parent.cell * 0.34
                            color: Theme.glassLight ? "#2B3445" : "#D8E0EE"
                        }

                        // Bottom-right: outlined accent frame
                        Rectangle {
                            x: parent.cell + parent.gap
                            y: parent.cell + parent.gap
                            width: parent.cell
                            height: parent.cell
                            radius: parent.cell * 0.34
                            color: "transparent"
                            border.width: Math.max(1.8, parent.cell * 0.18)
                            border.color: Theme.accent
                        }
                    }
                }
            }
        }

        // Settings: matching tonal squircle with precision 6-lobe hex-dial.
        Loader {
            active: root.kind === "settings"
            visible: active
            anchors.centerIn: parent
            readonly property real tileSize: Math.max(20, Math.round(parent.width * 0.86))
            width: tileSize
            height: tileSize
            sourceComponent: Item {
                anchors.fill: parent

                Rectangle {
                    y: Math.max(1, parent.width * 0.035)
                    width: parent.width
                    height: parent.height
                    radius: parent.width * 0.32
                    color: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.14) : Qt.rgba(0, 0, 0, 0.38)
                }

                Rectangle {
                    id: settingsTile
                    anchors.fill: parent
                    radius: parent.width * 0.32
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Theme.glassLight ? "#F4F6FA" : "#2C3240" }
                        GradientStop { position: 1.0; color: Theme.glassLight ? "#E2E7F0" : "#1C2029" }
                    }
                    border.width: 1
                    border.color: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.15)

                    Canvas {
                        id: settingsDialCanvas
                        anchors.centerIn: parent
                        width: Math.max(14, Math.round(settingsTile.width * 0.66))
                        height: width
                        antialiasing: true
                        property color inkCol: Theme.glassLight ? "#334155" : "#DCE3F0"
                        property color accentCol: Theme.accent
                        onWidthChanged: requestPaint()
                        onInkColChanged: requestPaint()
                        onAccentColChanged: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            const w = width;
                            const h = height;
                            const cx = w * 0.5;
                            const cy = h * 0.5;
                            const rOuter = w * 0.44;
                            const rValley = w * 0.335;
                            const rHole = w * 0.18;
                            const lobes = 6;
                            const step = (Math.PI * 2) / lobes;
                            const halfLobe = 0.25;

                            ctx.beginPath();
                            for (let i = 0; i < lobes; i++) {
                                const a = -Math.PI * 0.5 + i * step;
                                const a0 = a - halfLobe;
                                const a1 = a + halfLobe;
                                const x0 = cx + Math.cos(a0) * rValley;
                                const y0 = cy + Math.sin(a0) * rValley;
                                const x1 = cx + Math.cos(a1) * rValley;
                                const y1 = cy + Math.sin(a1) * rValley;
                                const cpX = cx + Math.cos(a) * rOuter;
                                const cpY = cy + Math.sin(a) * rOuter;
                                if (i === 0)
                                    ctx.moveTo(x0, y0);
                                else
                                    ctx.lineTo(x0, y0);
                                ctx.quadraticCurveTo(cpX, cpY, x1, y1);
                            }
                            ctx.closePath();

                            // Counter-clockwise inner hole for clean ring cutout
                            ctx.moveTo(cx + rHole, cy);
                            ctx.arc(cx, cy, rHole, 0, Math.PI * 2, true);
                            ctx.closePath();

                            ctx.fillStyle = inkCol;
                            ctx.fill("evenodd");

                            // Precision accent center core dot
                            ctx.beginPath();
                            ctx.arc(cx, cy, w * 0.105, 0, Math.PI * 2, false);
                            ctx.fillStyle = accentCol;
                            ctx.fill();
                        }
                    }
                }
            }
        }

        // Unity LauncherEntry unread badge.
        Rectangle {
            visible: root.badgeCount > 0 && root.presence > 0.7
            z: 5
            height: 18
            width: Math.max(18, badgeText.implicitWidth + 8)
            radius: 9
            x: parent.width - width + 2
            y: -2
            color: "#ef4444"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.35)

            Text {
                id: badgeText
                anchors.centerIn: parent
                text: root.badgeCount > 99 ? "99+" : String(root.badgeCount)
                color: "white"
                font.family: Theme.uiFont
                font.pixelSize: 10
                font.weight: Font.Bold
                renderType: Text.QtRendering
            }
        }

        // Unity LauncherEntry progress bar.
        Rectangle {
            visible: root.badgeProgress >= 0 && root.presence > 0.7
            z: 5
            width: parent.width * 0.78
            height: 4
            radius: 2
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2
            color: Theme.track

            Rectangle {
                height: parent.height
                width: Math.max(4, parent.width * Math.max(0, Math.min(1, root.badgeProgress)))
                radius: 2
                color: Theme.accent
            }
        }
    }

    readonly property bool pinArmedTip: root.dragging && root.slotKind === "run" && !!root.dockView && root.dockView.dragPinArmed

    Rectangle {
        visible: root.dragOutArmed || root.pinArmedTip
        x: {
            if (root.edge === "left")
                return iconBox.x + iconBox.width + 6;
            if (root.edge === "right")
                return iconBox.x - width - 6;
            return Math.round((root.width - width) / 2);
        }
        y: {
            if (root.edge === "top")
                return iconBox.y + iconBox.height + 6;
            if (root.edge === "bottom")
                return iconBox.y - height - 6;
            return Math.round((root.height - height) / 2);
        }
        width: removeTip.implicitWidth + 14
        height: 22
        radius: 11
        color: root.pinArmedTip ? Theme.accent : "#e5534b"

        Text {
            id: removeTip
            anchors.centerIn: parent
            text: root.pinArmedTip ? "松手固定" : (root.slotKind === "folder" ? "松手移除文件夹" : "松手移除")
            color: "white"
            font.family: Theme.uiFont
            font.pixelSize: 11
            font.weight: Font.Medium
        }
    }

    Rectangle {
        id: runDot
        readonly property string style: Config.indicatorStyle
        readonly property real len: {
            if (Config.theme === "md3")
                return root.active ? 16 : (root.windows > 1 ? 12 : 6);
            if (style === "line")
                return Math.round(root.baseIconSize * (root.active ? 0.46 : 0.28));
            if (style === "pill")
                return root.windows > 1 ? 18 : (root.active ? 12 : 8);
            return root.windows > 1 ? 12 : 4;
        }
        readonly property real thick: Config.theme === "md3" ? 3.5 : (style === "line" ? 3 : 4)
        readonly property real inset: (Config.theme === "md3" || style === "pill") ? 2.5 : (style === "line" ? 1.5 : 3)
        visible: root.windows > 0 && Config.runningIndicator
        width: root.vertical ? thick : len
        height: root.vertical ? len : thick
        radius: thick / 2
        x: root.edge === "left" ? inset : (root.edge === "right" ? root.width - width - inset : (root.width - width) / 2)
        y: root.edge === "top" ? inset : (root.edge === "bottom" ? root.height - height - inset : (root.height - height) / 2)
        color: root.demanding ? "#ff9f43" : (root.active ? (style === "line" ? Theme.accent : Theme.dotActive) : Theme.dot)
        property bool demandDim: false
        opacity: (root.demanding && demandDim) ? 0.38 : 1.0
        Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

        Timer {
            interval: 750
            repeat: true
            running: root.demanding && runDot.visible
            onTriggered: runDot.demandDim = !runDot.demandDim
            onRunningChanged: {
                if (!running)
                    runDot.demandDim = false;
            }
        }
    }

    function handleDrop(urls) {
        if (!urls || urls.length === 0 || root.leaving)
            return;
        if (root.kind === "trash") {
            TrashBin.trashUrls(urls);
            return;
        }
        if (root.kind === "folder") {
            if (FileActions.moveToFolder(urls, root.appId)) {
                nudge.restart();
                Config.toast("已移动到「" + root.folderName + "」");
            }
            return;
        }
        if (root.isGroup) {
            for (let i = 0; i < urls.length; i++) {
                const u = String(urls[i] || "");
                if (!u.endsWith(".desktop"))
                    continue;
                const slash = u.lastIndexOf("/");
                const base = (slash >= 0 ? u.slice(slash + 1) : u).slice(0, -".desktop".length);
                if (base)
                    Config.mergeIntoGroup(base, root.appId);
            }
            return;
        }
        if (root.isApp) {
            let allDesktop = true;
            const desktopIds = [];
            for (let i = 0; i < urls.length; i++) {
                const u = String(urls[i] || "");
                if (!u.endsWith(".desktop")) {
                    allDesktop = false;
                    break;
                }
                const slash = u.lastIndexOf("/");
                const base = (slash >= 0 ? u.slice(slash + 1) : u).slice(0, -".desktop".length);
                if (base)
                    desktopIds.push(base);
            }
            if (allDesktop && desktopIds.length > 0) {
                for (let i = 0; i < desktopIds.length; i++)
                    Config.pin(desktopIds[i]);
                return;
            }
            Tasks.openUrlsWithApp(root.appId, urls);
            nudge.restart();
            const label = (root.entry && root.entry.name) ? String(root.entry.name) : root.appId;
            Config.toast("正在使用「" + label + "」打开");
        }
    }

    HoverHandler {
        id: iconHover
        cursorShape: root.isManualSep ? (root.vertical ? Qt.SizeVerCursor : Qt.SizeHorCursor) : Qt.PointingHandCursor
        onHoveredChanged: {
            if (!root.dockView)
                return;
            if (hovered) {
                root.dockView.tipIcon = root.isManualSep ? null : root;
            } else if (root.dockView.tipIcon === root) {
                root.dockView.tipIcon = null;
            }
            root.dockView.onIconHovered(root, hovered);
        }
        onPointChanged: {
            if (hovered && root.dockView)
                root.dockView.pointerX = root.vertical ? (root.y + point.position.y) : (root.x + point.position.x);
        }
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        enabled: Config.wheelSwitch && root.isApp && root.windows > 0 && (!root.dockView || !root.dockView.overflowing)
        onWheel: event => {
            const dy = event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.angleDelta.y;
            if (dy === 0)
                return;
            const now = Date.now();
            if (now - root.lastWheelMs < 180)
                return;
            root.lastWheelMs = now;
            if (root.dockView)
                root.dockView.lastWheelSwitchMs = now;
            const scr = root.dockView ? root.dockView.screen : null;
            if (root.windows === 1)
                Tasks.setAppShade(root.taskKey, dy > 0, scr);
            else
                Tasks.cycleWindow(root.taskKey, dy > 0 ? -1 : 1, scr);
        }
    }

    DragHandler {
        id: reorder
        target: null
        enabled: (root.slotKind === "pin"
            || root.slotKind === "folder"
            || (root.slotKind === "run" && root.isApp && !Config.isPinned(root.appId)))
            && !Config.lockLayout && root.dockView && !root.leaving && root.presence > 0.85
        acceptedButtons: Qt.LeftButton
        dragThreshold: 14
        xAxis.enabled: true
        yAxis.enabled: true
        onActiveChanged: {
            if (active) {
                root.dragging = true;
                if (root.dockView)
                    root.dockView.beginDrag(root);
            } else {
                if (root.dockView)
                    root.dockView.finishDrag(root);
                root.dragging = false;
                root.dragDx = 0;
                root.dragDy = 0;
                root.dragOutArmed = false;
            }
        }
        onTranslationChanged: {
            if (!active)
                return;
            root.dragDx = activeTranslation.x;
            root.dragDy = activeTranslation.y;
            if (root.dockView) {
                if (root.slotKind === "pin" || root.slotKind === "folder") {
                    const thresh = root.dockView.plateHeight * 0.85;
                    if (root.edge === "top")
                        root.dragOutArmed = root.dragDy > thresh;
                    else if (root.edge === "left")
                        root.dragOutArmed = root.dragDx > thresh;
                    else if (root.edge === "right")
                        root.dragOutArmed = root.dragDx < -thresh;
                    else
                        root.dragOutArmed = root.dragDy < -thresh;
                } else {
                    root.dragOutArmed = false;
                }
                root.dockView.updateDrag(root);
            }
            if (Math.abs(activeTranslation.x) > 10 || Math.abs(activeTranslation.y) > 10)
                root.suppressTap = true;
        }
    }

    TapHandler {
        acceptedButtons: Qt.LeftButton
        acceptedModifiers: Qt.ShiftModifier
        enabled: !root.isManualSep && root.isApp
        onTapped: {
            if (root.suppressTap)
                return;
            if (!Tasks.launchNew(root.taskKey) && root.entry)
                Launch.entry(root.entry);
            nudge.restart();
        }
    }

    TapHandler {
        acceptedButtons: Qt.LeftButton
        acceptedModifiers: Qt.NoModifier
        enabled: !root.isManualSep
        onPressedChanged: {
            if (pressed) {
                root.suppressTap = false;
                if (root.dockView) {
                    root.dockView.lastPopupSwitchMs = Date.now();
                    if (root.dockView.groupOpen && root.isGroup && root.dockView.groupToken === root.appId && !root.dockView.groupPinned)
                        root.dockView.hoverCloseTimerStop();
                }
            }
            root.pressScale = pressed ? 0.94 : 1;
        }
        onTapped: {
            if (root.suppressTap)
                return;
            root.activate();
        }
    }

    TapHandler {
        acceptedButtons: Qt.MiddleButton
        enabled: root.isApp && Config.middleClick !== "none"
        onTapped: {
            if (Config.middleClick === "close") {
                if (root.windows > 0)
                    Tasks.closeAll(root.taskKey);
                return;
            }
            if (!Tasks.launchNew(root.taskKey) && root.entry)
                Launch.entry(root.entry);
            nudge.restart();
        }
    }

    TapHandler {
        acceptedButtons: Qt.RightButton
        gesturePolicy: TapHandler.WithinBounds
        enabled: !root.isManualSep && root.kind !== "settings"
        onTapped: {
            if (root.dockView)
                root.dockView.openMenu(root);
        }
    }

    component MiniAppIcon: Image {
        id: mini
        property string appId: ""
        property int pixel: 32
        readonly property var entry: {
            DesktopEntries.applications.values.length;
            return Favorites.lookup(mini.appId) || Tasks.resolveEntry(mini.appId);
        }
        readonly property var sources: Icons.forEntry(entry)
        property int attempt: 0
        onSourcesChanged: attempt = 0
        source: attempt < sources.length ? sources[attempt] : ""
        sourceSize: Qt.size(pixel, pixel)
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: false
        asynchronous: true
        onStatusChanged: {
            if (status === Image.Error && attempt + 1 < sources.length)
                attempt++;
        }
    }
}
