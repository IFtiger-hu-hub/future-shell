import QtQuick

Item {
    id: root

    property var dockView: null
    property bool opened: false
    property int barHeight: 48
    property bool lifeReady: false
    property real presence: 0
    property real presenceGoal: 0
    property bool settling: false

    readonly property bool vertical: dockView ? dockView.vertical : false
    readonly property real restWidth: 16 * presence
    width: vertical ? barHeight : restWidth
    height: vertical ? restWidth : barHeight
    opacity: presence < 0.001 ? 0 : Math.min(1, presence * 1.4)

    function trackSettle() {
        const moving = Math.abs(presence - presenceGoal) > 0.0015;
        if (moving === settling)
            return;
        settling = moving;
        if (dockView)
            dockView.settlingSlots = Math.max(0, dockView.settlingSlots + (moving ? 1 : -1));
    }

    function applyOpened(animate) {
        const goal = opened ? 1 : 0;
        if (!animate) {
            presence = goal;
            presenceGoal = goal;
            return;
        }
        presenceGoal = goal;
    }

    onOpenedChanged: {
        if (!lifeReady)
            return;
        applyOpened(dockView && dockView.layoutLive);
    }
    onPresenceGoalChanged: trackSettle()

    Component.onCompleted: {
        applyOpened(false);
        lifeReady = true;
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
        }
    }

    Rectangle {
        readonly property int lineLen: Math.round(Math.min(root.barHeight * 0.55, 36))
        width: root.vertical ? lineLen : 1
        height: root.vertical ? 1 : lineLen
        radius: 1
        anchors.centerIn: parent
        color: Theme.separator
    }
}
