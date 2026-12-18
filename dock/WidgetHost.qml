import QtQuick

Item {
    id: root

    property var dockView: null
    property string widgetId: ""
    property bool enter: false
    property bool leaving: false
    property bool lifeReady: false
    property int cellHeight: Config.iconSize + 12
    property real presence: 1
    property real presenceGoal: 1
    property bool settling: false

    readonly property bool vertical: dockView ? dockView.vertical : false
    readonly property real contentSpan: loader.item ? Math.max(8, vertical ? loader.item.implicitHeight : loader.item.implicitWidth) : 0
    readonly property real restWidth: contentSpan * presence
    width: vertical ? cellHeight : restWidth
    height: vertical ? restWidth : cellHeight
    opacity: presence < 0.001 ? 0 : Math.min(1, presence * 1.25)

    function retarget() {
        presenceGoal = leaving ? 0 : 1;
    }

    function trackSettle() {
        const moving = Math.abs(presence - presenceGoal) > 0.0015;
        if (moving === settling)
            return;
        settling = moving;
        if (dockView)
            dockView.settlingSlots = Math.max(0, dockView.settlingSlots + (moving ? 1 : -1));
    }

    onEnterChanged: {
        if (lifeReady || !enter)
            return;
        presence = 0;
        presenceGoal = 0;
    }
    onLeavingChanged: if (lifeReady) retarget()
    onPresenceGoalChanged: trackSettle()

    Component.onCompleted: {
        if (enter) {
            presence = 0;
            presenceGoal = 0;
            lifeReady = true;
            Qt.callLater(retarget);
        } else {
            presence = leaving ? 0 : 1;
            presenceGoal = presence;
            lifeReady = true;
        }
    }

    Component.onDestruction: {
        if (settling && dockView)
            dockView.settlingSlots = Math.max(0, dockView.settlingSlots - 1);
    }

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
            if (next === 0 && root.leaving && root.dockView)
                root.dockView.releaseSlot("widget", root.widgetId);
        }
    }

    Loader {
        id: loader
        anchors.centerIn: parent
        source: root.widgetId !== "" ? Widgets.sourceFor(root.widgetId) : ""
        onStatusChanged: {
            if (status === Loader.Error)
                console.warn("future-dock: widget failed:", root.widgetId, source);
        }
    }
}
