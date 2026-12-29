import QtQuick
import "../../tray/theme"
import "../../tray/components"
import "../../dock" as DockMod
import ".."

// Tactile Bento Meeting Countdown & Day Timeline Card (3x2)
// Left: live countdown ("25 分钟") + next/active event title & location.
// Right: secondary upcoming event with avatar + inline quick-add schedule creator.
// Bottom: full-width 09:00..18:00 day timeline track with colored blocks & sliding red "now" playhead.
BentoCard {
    id: root
    widgetCols: 3
    widgetRows: 2

    property bool addingEvent: false
    property real draftHour: 14.0
    property int draftToneIdx: 0

    readonly property var toneOptions: ["ink", "yellow", "green", "blue"]

    Component.onDestruction: {
        if (root.addingEvent || evTitleInput.activeFocus)
            DesktopWidgetManager.setKeyboardFocus(false);
    }

    Connections {
        target: DesktopWidgetManager
        function onWantKeyboardFocusChanged() {
            if (!DesktopWidgetManager.wantKeyboardFocus && root.addingEvent) {
                root.addingEvent = false;
                evTitleInput.focus = false;
            }
        }
    }

    readonly property real startTrackHour: 9.0
    readonly property real endTrackHour: 18.0
    readonly property real spanHours: endTrackHour - startTrackHour

    readonly property var liveNow: DockMod.WidgetService.now || new Date()
    readonly property real currentHour: root.previewMode
        ? 10.083 // 10:05 -> "25 分钟" before 10:30 Design Review
        : (liveNow.getHours() + liveNow.getMinutes() / 60.0)

    readonly property var eventsList: root.previewMode
        ? [
            { id: 1, title: "设计评审", meta: "会议室 4", start: 10.5, dur: 1.0,  tone: "ink" },
            { id: 2, title: "午餐小聚", meta: "与伙伴",   start: 12.5, dur: 1.0,  tone: "yellow" },
            { id: 3, title: "代码走查", meta: "线上同步", start: 15.0, dur: 1.25, tone: "green" }
        ]
        : (DesktopWidgetManager.bentoEvents || [])

    function fmtHour(hVal) {
        const totalMin = Math.round((Number(hVal) || 0) * 60);
        const hh = Math.floor(totalMin / 60) % 24;
        const mm = totalMin % 60;
        return String(hh).padStart(2, "0") + ":" + String(mm).padStart(2, "0");
    }

    function blockFill(tone) {
        if (tone === "yellow")
            return "#FACC15";
        if (tone === "green")
            return "#4ADE80";
        if (tone === "blue")
            return "#55A8FF";
        return root.inkColor;
    }

    // Resolve primary (ongoing or next upcoming) and secondary follow-up event
    readonly property var resolvedPair: {
        const list = root.eventsList;
        const cur = root.currentHour;
        let primary = null;
        let secondary = null;
        for (let i = 0; i < list.length; i++) {
            const ev = list[i];
            if (!ev)
                continue;
            const st = Number(ev.start) || 9;
            const en = st + (Number(ev.dur) || 1);
            if (en > cur) {
                if (!primary)
                    primary = ev;
                else if (!secondary) {
                    secondary = ev;
                    break;
                }
            }
        }
        if (!primary && list.length > 0)
            primary = list[list.length - 1];
        return { primary: primary, secondary: secondary };
    }

    readonly property var primaryEv: resolvedPair.primary
    readonly property var secondaryEv: resolvedPair.secondary

    readonly property string countdownLabel: {
        const ev = root.primaryEv;
        if (!ev)
            return "今日空闲";
        const st = Number(ev.start) || 0;
        const en = st + (Number(ev.dur) || 1);
        const cur = root.currentHour;
        if (cur >= st && cur < en)
            return "进行中";
        if (cur >= en)
            return "今日已完";
        const diffMin = Math.max(1, Math.round((st - cur) * 60));
        if (diffMin < 60)
            return diffMin + " 分钟";
        const h = Math.floor(diffMin / 60);
        const m = diffMin % 60;
        return m > 0 ? (h + " 小时 " + m + " 分") : (h + " 小时");
    }

    function openAddBar() {
        if (root.previewMode)
            return;
        evTitleInput.text = "";
        root.draftHour = Math.max(9.0, Math.min(17.0, Math.ceil(root.currentHour * 2) / 2));
        root.addingEvent = true;
        DesktopWidgetManager.setKeyboardFocus(true);
        Qt.callLater(() => evTitleInput.forceActiveFocus());
    }

    function submitNewEvent() {
        const t = evTitleInput.text.trim();
        if (t !== "") {
            const tone = root.toneOptions[root.draftToneIdx % root.toneOptions.length];
            DesktopWidgetManager.addBentoEvent(t, "桌面日程", root.draftHour, 1.0, tone);
        }
        root.addingEvent = false;
        evTitleInput.focus = false;
        DesktopWidgetManager.setKeyboardFocus(false);
    }

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        // 1. Top Hero Section (or Inline Quick-Add Schedule Bar)
        Item {
            width: parent.width
            height: 78

            // Normal Split Hero View
            Item {
                visible: !root.addingEvent
                anchors.fill: parent

                // Left: Countdown + Primary Event Title & Time/Location
                Column {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    width: 148
                    spacing: 2

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: root.countdownLabel
                        font.family: ThemeState.uiFont
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: 24
                        font.weight: Font.Bold
                        lineHeight: 0.95
                        color: root.countdownLabel === "进行中" ? root.accentRed : root.inkColor
                    }

                    Item { width: 1; height: 2 }

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: root.primaryEv ? String(root.primaryEv.title || "") : "点击右侧新增日程"
                        font.family: ThemeState.uiFont
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        color: root.inkColor
                    }

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: root.primaryEv
                            ? (root.fmtHour(root.primaryEv.start) + (root.primaryEv.meta ? (" · " + root.primaryEv.meta) : ""))
                            : "点击色块可移除单条日程"
                        font.family: ThemeState.uiFont
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: root.mutedColor
                    }
                }

                // Right: Quick "+ 日程" pill + Secondary Upcoming Event with Avatar
                Column {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    width: 110
                    spacing: 8

                    Row {
                        anchors.right: parent.right
                        spacing: 4

                        BentoPillButton {
                            visible: !root.previewMode && root.eventsList.length === 0
                            label: "示例"
                            primary: false
                            pillHeight: 23
                            horizontalPad: 8
                            fontSize: 10
                            onClicked: DesktopWidgetManager.resetBentoEvents()
                        }

                        BentoPillButton {
                            label: "+ 日程"
                            primary: false
                            enabledClick: !root.previewMode
                            pillHeight: 23
                            horizontalPad: 9
                            fontSize: 10
                            onClicked: root.openAddBar()
                        }
                    }

                    // Follow-up secondary event preview
                    Column {
                        visible: root.secondaryEv !== null
                        width: parent.width
                        spacing: 2

                        Row {
                            spacing: 5
                            Rectangle {
                                width: 18
                                height: 18
                                radius: 9
                                color: root.secondaryEv ? root.blockFill(root.secondaryEv.tone) : root.accentYellow

                                Md3Icon {
                                    anchors.centerIn: parent
                                    name: "person"
                                    size: 11
                                    fill: 1.0
                                    color: "#111315"
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 86
                                elide: Text.ElideRight
                                text: root.secondaryEv ? String(root.secondaryEv.title || "") : ""
                                font.family: ThemeState.uiFont
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                color: root.inkColor
                            }
                        }

                        Text {
                            text: root.secondaryEv ? ("下一场 " + root.fmtHour(root.secondaryEv.start)) : ""
                            font.family: ThemeState.uiFont
                            font.features: ({ "tnum": 1 })
                            font.pixelSize: 10
                            font.weight: Font.Medium
                            color: root.mutedColor
                        }
                    }
                }
            }

            // Inline Quick-Add Schedule Creator
            Column {
                visible: root.addingEvent
                anchors.fill: parent
                spacing: 7

                Rectangle {
                    width: parent.width
                    height: 30
                    radius: 10
                    color: root.subtleBg
                    border.width: 1
                    border.color: root.accentBlue

                    TextInput {
                        id: evTitleInput
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: ThemeState.uiFont
                        font.pixelSize: 12
                        color: root.inkColor
                        clip: true

                        Text {
                            visible: evTitleInput.text === ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: "输入日程名称（如：产品评审）..."
                            font.family: ThemeState.uiFont
                            font.pixelSize: 11
                            color: root.faintColor
                        }

                        Keys.onReturnPressed: root.submitNewEvent()
                        Keys.onEnterPressed: root.submitNewEvent()
                        Keys.onEscapePressed: {
                            root.addingEvent = false;
                            DesktopWidgetManager.setKeyboardFocus(false);
                        }
                    }
                }

                Row {
                    width: parent.width
                    spacing: 6

                    // Time adjuster pill (-0.5h / HH:MM / +0.5h)
                    Rectangle {
                        height: 26
                        width: 96
                        radius: 13
                        color: root.subtleBg

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: "−"
                                font.family: ThemeState.uiFont
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                color: root.inkColor
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.draftHour = Math.max(9.0, root.draftHour - 0.5)
                                }
                            }

                            Text {
                                text: root.fmtHour(root.draftHour)
                                font.family: ThemeState.uiFont
                                font.features: ({ "tnum": 1 })
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                color: root.inkColor
                            }

                            Text {
                                text: "+"
                                font.family: ThemeState.uiFont
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                color: root.inkColor
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.draftHour = Math.min(17.5, root.draftHour + 0.5)
                                }
                            }
                        }
                    }

                    // Color tone dot selector
                    Rectangle {
                        width: 26
                        height: 26
                        radius: 13
                        color: root.subtleBg

                        Rectangle {
                            anchors.centerIn: parent
                            width: 14
                            height: 14
                            radius: 7
                            color: root.blockFill(root.toneOptions[root.draftToneIdx % root.toneOptions.length])
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.draftToneIdx = (root.draftToneIdx + 1) % root.toneOptions.length
                        }
                    }

                    BentoPillButton {
                        label: "保存"
                        primary: true
                        pillHeight: 26
                        horizontalPad: 12
                        onClicked: root.submitNewEvent()
                    }

                    BentoPillButton {
                        label: "取消"
                        primary: false
                        pillHeight: 26
                        horizontalPad: 10
                        onClicked: {
                            root.addingEvent = false;
                            DesktopWidgetManager.setKeyboardFocus(false);
                        }
                    }
                }
            }
        }

        // 2. Bottom Full-Width Day Timeline Track (09:00 .. 18:00) + Sliding Red "now" Playhead
        Item {
            id: timelineStage
            width: parent.width
            height: 60

            // Track background
            Rectangle {
                id: timelineTrack
                anchors.top: parent.top
                anchors.topMargin: 6
                anchors.left: parent.left
                anchors.right: parent.right
                height: 30
                radius: 8
                color: root.subtleBg

                // Subtle hour vertical tick dividers inside track
                Repeater {
                    model: 8
                    delegate: Rectangle {
                        required property int index
                        x: Math.round(((index + 1) / 9.0) * timelineTrack.width)
                        y: 5
                        width: 1
                        height: timelineTrack.height - 10
                        color: root.isLight ? "#E2E6EC" : "#313642"
                    }
                }

                // Event blocks along 09:00..18:00
                Repeater {
                    model: root.eventsList
                    delegate: Rectangle {
                        id: evBlock
                        required property var modelData

                        readonly property real stClamped: Math.max(root.startTrackHour, Math.min(root.endTrackHour - 0.25, Number(modelData.start) || 10))
                        readonly property real enClamped: Math.max(stClamped + 0.35, Math.min(root.endTrackHour, (Number(modelData.start) || 10) + (Number(modelData.dur) || 1)))

                        x: Math.round(((stClamped - root.startTrackHour) / root.spanHours) * timelineTrack.width)
                        y: 4
                        width: Math.max(12, Math.round(((enClamped - stClamped) / root.spanHours) * timelineTrack.width))
                        height: timelineTrack.height - 8
                        radius: 6
                        color: root.blockFill(String(modelData.tone || "ink"))
                        opacity: evArea.containsMouse ? 0.82 : 1.0

                        MouseArea {
                            id: evArea
                            anchors.fill: parent
                            enabled: !root.previewMode
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: DesktopWidgetManager.removeBentoEvent(evBlock.modelData.id)
                        }
                    }
                }
            }

            // Sliding Alert Red "now" vertical playhead cursor
            Item {
                readonly property real ratio: Math.max(0.0, Math.min(1.0, (root.currentHour - root.startTrackHour) / root.spanHours))
                x: Math.round(ratio * timelineTrack.width - 3)
                y: 1
                width: 6
                height: 40
                z: 5

                Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                // Top red playhead cap dot
                Rectangle {
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 6
                    height: 6
                    radius: 3
                    color: root.accentRed
                }

                // Vertical red cursor line
                Rectangle {
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.topMargin: 3
                    width: 2
                    radius: 1
                    color: root.accentRed
                }
            }

            // Bottom hour scale numerals (9, 11, 13, 15, 17, 18)
            Item {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 14

                Repeater {
                    model: [
                        { h: 9,  lbl: "9" },
                        { h: 11, lbl: "11" },
                        { h: 13, lbl: "13" },
                        { h: 15, lbl: "15" },
                        { h: 17, lbl: "17" },
                        { h: 18, lbl: "18" }
                    ]
                    delegate: Text {
                        required property var modelData
                        readonly property real rx: ((modelData.h - root.startTrackHour) / root.spanHours) * timelineTrack.width
                        x: Math.max(0, Math.min(timelineTrack.width - implicitWidth, Math.round(rx - implicitWidth * 0.5)))
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.lbl
                        font.family: ThemeState.uiFont
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: 10
                        font.weight: Font.Medium
                        color: root.faintColor
                    }
                }
            }
        }
    }
}
