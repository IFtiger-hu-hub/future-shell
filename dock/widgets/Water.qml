// widget: 喝水打卡
// span: 2
// minSpan: 1
// priority: 48
// popup:
// desc: 点击 +250 ml · 与桌面喝水卡实时同步

import QtQuick
import ".."
import "../../tray/theme"
import "../../shared"
import "../../widgets" as WidgetsMod

Item {
    id: root

    property var dockView: null
    property bool vertical: false
    property int spanUnits: 2
    property int iconUnit: Config.iconSize
    property bool popupOpen: false

    readonly property int ml: WidgetsMod.DesktopWidgetManager.waterMl
    readonly property int goal: WidgetsMod.DesktopWidgetManager.waterGoalMl

    function handlePrimaryClick(mx, my) {
        WidgetsMod.DesktopWidgetManager.addWater(250);
        Config.toast("已记录喝水 +250 ml（今日 " + WidgetsMod.DesktopWidgetManager.waterMl + " ml）");
    }

    // Horizontal 2x1 / 3x1
    Column {
        visible: !root.vertical && root.spanUnits >= 2
        anchors.fill: parent
        anchors.leftMargin: Math.max(9, Math.round(root.iconUnit * 0.18))
        anchors.rightMargin: Math.max(9, Math.round(root.iconUnit * 0.18))
        anchors.topMargin: Math.max(6, Math.round(root.iconUnit * 0.12))
        anchors.bottomMargin: Math.max(6, Math.round(root.iconUnit * 0.12))
        spacing: Math.max(4, Math.round(root.iconUnit * 0.08))

        Item {
            width: parent.width
            height: Math.max(14, Math.round(root.iconUnit * 0.30))

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: root.ml + " ml"
                color: Theme.text
                font.family: Theme.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(11, Math.round(root.iconUnit * 0.25))
                font.weight: Font.Bold
                renderType: Text.QtRendering
            }

            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: plusTxt.implicitWidth + 8
                height: Math.max(14, Math.round(root.iconUnit * 0.28))
                radius: height * 0.5
                color: ThemeState.m3primary

                Text {
                    id: plusTxt
                    anchors.centerIn: parent
                    text: "+250"
                    color: ThemeState.m3onPrimary
                    font.family: Theme.uiFont
                    font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.16))
                    font.weight: Font.Bold
                    renderType: Text.QtRendering
                }
            }
        }

        M3SegmentedBar {
            width: parent.width
            height: Math.max(12, parent.height - Math.max(14, Math.round(root.iconUnit * 0.30)) - parent.spacing)
            segments: 8
            spacing: 2.5
            pillRadius: 4
            progress: Math.min(1.0, root.ml / Math.max(1, root.goal))
            activeColor: ThemeState.m3primary
            inactiveColor: ThemeState.m3primaryContainer
        }
    }

    // Compact 1x1 / Vertical
    Column {
        visible: root.vertical || root.spanUnits < 2
        anchors.centerIn: parent
        spacing: 1

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "water_drop"
            font.family: Theme.symbolFont
            font.pixelSize: Math.max(15, Math.round(root.iconUnit * 0.34))
            font.variableAxes: ({ "FILL": 1.0, "wght": 600, "GRAD": 0, "opsz": 20 })
            color: ThemeState.m3primary
            renderType: Text.QtRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Math.round(root.ml / 250) + "杯"
            color: Theme.text
            font.family: Theme.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.22))
            font.weight: Font.Bold
            renderType: Text.QtRendering
        }
    }
}
