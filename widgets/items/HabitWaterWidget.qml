import QtQuick
import "../../tray/theme"
import "../../tray/components"
import "../../shared"
import ".."

// M3 Expressive Water Intake Habit Tracker (3x2) with Undo (-250ml) & Customizable Goal
Rectangle {
    id: root
    property int widgetCols: 3
    property int widgetRows: 2
    property bool previewMode: false

    radius: 28
    color: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh

    readonly property int ml: DesktopWidgetManager.waterMl
    readonly property int goal: DesktopWidgetManager.waterGoalMl
    readonly property int glasses: Math.round(ml / 250)
    readonly property int goalGlasses: Math.max(1, Math.round(goal / 250))

    function cycleGoal() {
        const goals = [1500, 2000, 2500, 3000];
        const idx = goals.indexOf(DesktopWidgetManager.waterGoalMl);
        DesktopWidgetManager.waterGoalMl = goals[(idx + 1) % goals.length];
        DesktopWidgetManager.saveState();
    }

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        Item {
            width: parent.width
            height: 36

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: root.ml + " ml"
                font.family: ThemeState.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: 28
                font.weight: Font.Bold
                color: ThemeState.m3onSurface
            }

            // Clickable Goal Pill on right
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 30
                width: goalCol.implicitWidth + 18
                radius: 15
                color: ThemeState.m3primaryContainer

                Column {
                    id: goalCol
                    anchors.centerIn: parent
                    spacing: 0

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "目标 " + root.goal + " ml"
                        font.family: ThemeState.uiFont
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: ThemeState.m3onPrimaryContainer
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.glasses + " / " + root.goalGlasses + " 杯 (点切目标)"
                        font.family: ThemeState.uiFont
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: 9
                        font.weight: Font.Medium
                        color: ThemeState.m3onPrimaryContainer
                        opacity: 0.8
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !root.previewMode
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.cycleGoal()
                }
            }
        }

        // 8-segment rounded square pills
        M3SegmentedBar {
            width: parent.width
            height: 38
            segments: root.goalGlasses
            spacing: 5
            pillRadius: 10
            progress: Math.min(1.0, root.ml / Math.max(1, root.goal))
            activeColor: ThemeState.m3primary
            inactiveColor: ThemeState.m3primaryContainer
        }

        // Bottom controls: -250ml undo + Big +250 ml primary pill + Reset circle
        Row {
            width: parent.width
            height: 44
            spacing: 8

            Rectangle {
                width: 44
                height: 44
                radius: 22
                color: ThemeState.m3secondaryContainer
                opacity: root.ml > 0 ? 1.0 : 0.45

                Md3Icon {
                    anchors.centerIn: parent
                    name: "remove"
                    size: 20
                    weight: 700
                    color: ThemeState.m3onSecondaryContainer
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !root.previewMode && root.ml > 0
                    cursorShape: Qt.PointingHandCursor
                    onClicked: DesktopWidgetManager.addWater(-250)
                }
            }

            Rectangle {
                width: parent.width - 104
                height: 44
                radius: 22
                color: ThemeState.m3primary

                Row {
                    anchors.centerIn: parent
                    spacing: 6

                    Md3Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "add"
                        size: 18
                        weight: 700
                        color: ThemeState.m3onPrimary
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "喝一杯 +250 ml"
                        font.family: ThemeState.uiFont
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        color: ThemeState.m3onPrimary
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !root.previewMode
                    cursorShape: Qt.PointingHandCursor
                    onClicked: DesktopWidgetManager.addWater(250)
                }
            }

            Rectangle {
                width: 44
                height: 44
                radius: 22
                color: ThemeState.m3secondaryContainer

                Md3Icon {
                    anchors.centerIn: parent
                    name: "refresh"
                    size: 20
                    color: ThemeState.m3onSecondaryContainer
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !root.previewMode
                    cursorShape: Qt.PointingHandCursor
                    onClicked: DesktopWidgetManager.resetWater()
                }
            }
        }
    }
}
