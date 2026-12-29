import QtQuick
import "../../tray/theme"
import "../../tray/components"
import "../../dock" as DockMod
import ".."

// Tactile Bento Weekly Morning/Night Supplement & Habit Adherence Matrix Card (3x2)
// Left column: dose/habit status ("今日 2 项"), schedule hint, color-coded dot legend, and "打卡" CTA.
// Right column: 7-weekday (一..日) x 2-period (早间 ☀ / 晚间 ☾) rounded slot grid with colored dots & active blue ring.
BentoCard {
    id: root
    widgetCols: 3
    widgetRows: 2

    readonly property var presets: [
        { titleUnit: "粒维他命", itemA: "铁剂 · 维C", itemB: "维生素 B12", dayHint: "13:00 · 随餐", nightHint: "21:00 · 睡前" },
        { titleUnit: "项微习惯", itemA: "晨间专注",   itemB: "晚间阅读",   dayHint: "09:00 · 晨间", nightHint: "21:30 · 睡前" },
        { titleUnit: "组健康卡", itemA: "肩颈拉伸",   itemB: "核心训练",   dayHint: "11:30 · 午间", nightHint: "19:30 · 晚间" }
    ]

    readonly property var activePreset: presets[root.previewMode ? 0 : (DesktopWidgetManager.bentoHabitPreset % presets.length)]
    readonly property var slots: root.previewMode
        ? [1, 1, 1, 1, 0, 0, 0,  1, 1, 1, 1, 0, 0, 0]
        : (DesktopWidgetManager.bentoHabitSlots || [0, 0, 0, 0, 0, 0, 0,  0, 0, 0, 0, 0, 0, 0])

    readonly property var nowDate: DockMod.WidgetService.now || new Date()
    readonly property int todayCol: root.previewMode ? 4 : ((nowDate.getDay() + 6) % 7) // Monday = 0 .. Sunday = 6
    readonly property int todayDaySlot: todayCol
    readonly property int todayNightSlot: 7 + todayCol

    readonly property bool dayDone: !!(slots[todayDaySlot])
    readonly property bool nightDone: !!(slots[todayNightSlot])

    // Active target slot: morning first if undone, otherwise evening
    readonly property int targetSlot: !dayDone ? todayDaySlot : todayNightSlot
    readonly property bool allTodayDone: dayDone && nightDone

    readonly property string heroTitle: {
        if (!dayDone && !nightDone)
            return "2 " + activePreset.titleUnit;
        if (!dayDone || !nightDone)
            return "1 " + activePreset.titleUnit;
        return "今日已完";
    }

    readonly property string heroSubtitle: {
        if (!dayDone)
            return activePreset.dayHint;
        if (!nightDone)
            return activePreset.nightHint;
        let total = 0;
        for (let i = 0; i < slots.length; i++)
            if (slots[i]) total++;
        return "本周已打卡 " + total + " / 14";
    }

    Row {
        anchors.fill: parent
        anchors.margins: 13
        spacing: 10

        // 1. Left Column: Status + Legend (click to switch preset) + Take/Undo Pill
        Item {
            width: 100
            height: parent.height

            Column {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: 3

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root.heroTitle
                    font.family: ThemeState.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 19
                    font.weight: Font.Bold
                    lineHeight: 0.96
                    color: root.allTodayDone ? root.accentGreen : root.inkColor
                }

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root.heroSubtitle
                    font.family: ThemeState.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    color: root.mutedColor
                }

                Item { width: 1; height: 6 }

                // Clickable Dual-Dot Legend (cycles Vitamin / Habit / Fitness preset)
                Item {
                    width: parent.width
                    height: legendCol.implicitHeight

                    Column {
                        id: legendCol
                        width: parent.width
                        spacing: 5

                        Row {
                            spacing: 6
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 7
                                height: 7
                                radius: 3.5
                                color: root.accentOrange
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 86
                                elide: Text.ElideRight
                                text: root.activePreset.itemA
                                font.family: ThemeState.uiFont
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: root.inkColor
                            }
                        }

                        Row {
                            spacing: 6
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 7
                                height: 7
                                radius: 3.5
                                color: root.accentBlue
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 86
                                elide: Text.ElideRight
                                text: root.activePreset.itemB
                                font.family: ThemeState.uiFont
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: root.inkColor
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.previewMode
                        cursorShape: Qt.PointingHandCursor
                        onClicked: DesktopWidgetManager.cycleBentoHabitPreset()
                    }
                }
            }

            // Bottom Primary CTA ("打卡" -> morphs to secondary "撤销" when today completed)
            BentoPillButton {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                label: root.allTodayDone ? "撤销晚间" : "打卡"
                primary: !root.allTodayDone
                enabledClick: !root.previewMode
                pillHeight: 27
                horizontalPad: 14
                onClicked: DesktopWidgetManager.toggleBentoHabitSlot(root.allTodayDone ? root.todayNightSlot : root.targetSlot)
            }
        }

        // 2. Right Column: 7-Weekday (一..日) x 2-Period (Sun/Moon) Rounded Matrix
        Column {
            width: 156
            height: parent.height
            spacing: 5

            // Weekday header row (14px icon gutter + 7 columns)
            Row {
                width: parent.width
                height: 14
                spacing: 3

                Item { width: 13; height: 14 }

                Repeater {
                    model: ["一", "二", "三", "四", "五", "六", "日"]
                    delegate: Text {
                        required property string modelData
                        required property int index
                        width: 18
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        font.family: ThemeState.uiFont
                        font.pixelSize: 9
                        font.weight: index === root.todayCol ? Font.Bold : Font.DemiBold
                        color: index === root.todayCol ? root.accentBlue : root.faintColor
                    }
                }
            }

            // Two period rows: 0 = Day (wb_sunny), 1 = Night (dark_mode)
            Repeater {
                model: 2
                delegate: Row {
                    id: periodRow
                    required property int index
                    readonly property bool isNightRow: index === 1

                    width: parent.width
                    height: 68
                    spacing: 3

                    // Sun / Moon period indicator
                    Item {
                        width: 13
                        height: parent.height

                        Md3Icon {
                            anchors.centerIn: parent
                            name: periodRow.isNightRow ? "dark_mode" : "wb_sunny"
                            size: 11
                            fill: 1.0
                            color: periodRow.isNightRow ? root.accentBlue : root.accentOrange
                        }
                    }

                    // 7 weekday cells
                    Repeater {
                        model: 7
                        delegate: Rectangle {
                            id: cellBox
                            required property int index

                            readonly property int slotIndex: (periodRow.isNightRow ? 7 : 0) + index
                            readonly property bool checked: !!(root.slots[slotIndex])
                            readonly property bool isTarget: !root.allTodayDone && (slotIndex === root.targetSlot)

                            width: 18
                            height: parent.height
                            radius: 6
                            color: isTarget
                                ? root.accentBlueSoft
                                : (cellMouse.containsMouse ? root.subtleHoverBg : root.subtleBg)
                            border.width: isTarget ? 1.7 : 0
                            border.color: root.accentBlue
                            scale: cellMouse.pressed ? 0.92 : 1.0

                            Behavior on color { ColorAnimation { duration: 130 } }
                            Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                            // Dual tactile supplement/habit dots when checked
                            Column {
                                visible: cellBox.checked
                                anchors.centerIn: parent
                                spacing: 5

                                Rectangle {
                                    width: 7
                                    height: 7
                                    radius: 3.5
                                    color: root.accentOrange
                                }

                                Rectangle {
                                    width: 7
                                    height: 7
                                    radius: 3.5
                                    color: root.accentBlue
                                }
                            }

                            // Subtle target "+" dot when active & unchecked
                            Text {
                                visible: cellBox.isTarget && !cellBox.checked
                                anchors.centerIn: parent
                                text: "+"
                                font.family: ThemeState.uiFont
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                color: root.accentBlue
                            }

                            MouseArea {
                                id: cellMouse
                                anchors.fill: parent
                                enabled: !root.previewMode
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: DesktopWidgetManager.toggleBentoHabitSlot(cellBox.slotIndex)
                            }
                        }
                    }
                }
            }
        }
    }
}
