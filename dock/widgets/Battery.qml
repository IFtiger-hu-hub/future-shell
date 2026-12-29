// widget: 分段电量
// span: 2
// minSpan: 1
// priority: 75
// popup:
// desc: M3 分段胶囊电量条 · 充电状态

import QtQuick
import ".."
import "../../tray/theme"
import "../../tray/services"
import "../../shared"

Item {
    id: root

    property var dockView: null
    property bool vertical: false
    property int spanUnits: 2
    property int iconUnit: Config.iconSize
    property bool popupOpen: false

    readonly property int pct: SystemServices.hasBattery ? SystemServices.batteryPercent : 100
    readonly property bool charging: SystemServices.batteryCharging

    function handlePrimaryClick(mx, my) {
        ThemeState.openBarPopup("battery", dockView ? dockView.screenName : "");
    }

    // 1. Horizontal 2x1 / 3x1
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

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.pct + "%"
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: Math.max(11, Math.round(root.iconUnit * 0.27))
                    font.weight: Font.Bold
                    renderType: Text.QtRendering
                }

                Text {
                    visible: root.charging
                    anchors.verticalCenter: parent.verticalCenter
                    text: "bolt"
                    font.family: Theme.symbolFont
                    font.pixelSize: Math.max(12, Math.round(root.iconUnit * 0.25))
                    font.variableAxes: ({ "FILL": 1.0, "wght": 600, "GRAD": 0, "opsz": 20 })
                    color: ThemeState.m3primary
                    renderType: Text.QtRendering
                }
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: root.charging ? "充电" : "电量"
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.18))
                font.weight: Font.Medium
                renderType: Text.QtRendering
            }
        }

        M3SegmentedBar {
            width: parent.width
            height: Math.max(12, parent.height - Math.max(14, Math.round(root.iconUnit * 0.30)) - parent.spacing)
            segments: root.spanUnits >= 3 ? 10 : 6
            spacing: 3
            progress: root.pct / 100.0
            activeColor: root.pct <= 20 && !root.charging ? ThemeState.m3error : ThemeState.m3primary
            inactiveColor: ThemeState.m3primaryContainer
        }
    }

    // 2. Compact 1x1 / Vertical
    Column {
        visible: root.vertical || root.spanUnits < 2
        anchors.centerIn: parent
        spacing: 2

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.charging ? "bolt" : SystemServices.batteryIcon
            font.family: Theme.symbolFont
            font.pixelSize: Math.max(15, Math.round(root.iconUnit * 0.34))
            font.variableAxes: ({ "FILL": 1.0, "wght": 600, "GRAD": 0, "opsz": 20 })
            color: root.pct <= 20 && !root.charging ? ThemeState.m3error : ThemeState.m3primary
            renderType: Text.QtRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.pct + "%"
            color: Theme.text
            font.family: Theme.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(10, Math.round(root.iconUnit * 0.24))
            font.weight: Font.Bold
            renderType: Text.QtRendering
        }
    }
}
