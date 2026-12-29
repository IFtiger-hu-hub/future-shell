// widget: 系统监控
// span: 2
// minSpan: 1
// priority: 55
// popup:
// desc: CPU 负载 · 温度 · 内存实时监测

import QtQuick
import ".."
import "../../tray/theme"
import "../../widgets" as WidgetsMod

Item {
    id: root

    property var dockView: null
    property bool vertical: false
    property int spanUnits: 2
    property int iconUnit: Config.iconSize
    property bool popupOpen: false

    property bool _retained: false
    readonly property bool wantMonitor: !dockView || dockView.revealed

    function _syncRetain() {
        if (wantMonitor && !_retained) {
            _retained = true;
            WidgetsMod.SystemMonitorService.retain();
        } else if (!wantMonitor && _retained) {
            _retained = false;
            WidgetsMod.SystemMonitorService.release();
        }
    }

    onWantMonitorChanged: _syncRetain()
    Component.onCompleted: _syncRetain()
    Component.onDestruction: {
        if (_retained) {
            _retained = false;
            WidgetsMod.SystemMonitorService.release();
        }
    }

    readonly property int cpuPct: WidgetsMod.SystemMonitorService.ready ? WidgetsMod.SystemMonitorService.cpuPercent : 0
    readonly property int memPct: WidgetsMod.SystemMonitorService.ready ? WidgetsMod.SystemMonitorService.memPercent : 0
    readonly property int tempC: WidgetsMod.SystemMonitorService.cpuTempC

    function handlePrimaryClick(mx, my) {
        WidgetsMod.SystemMonitorService.refreshNow();
    }

    // 1. Horizontal 2x1 / 3x1
    Row {
        visible: !root.vertical && root.spanUnits >= 2
        anchors.fill: parent
        anchors.margins: Math.max(6, Math.round(root.iconUnit * 0.12))
        spacing: Math.max(5, Math.round(root.iconUnit * 0.10))

        Rectangle {
            width: (parent.width - parent.spacing) * 0.52
            height: parent.height
            radius: Math.max(10, Math.round(height * 0.34))
            color: ThemeState.m3primaryContainer

            Column {
                anchors.centerIn: parent
                spacing: 0
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "CPU"
                    color: ThemeState.m3onPrimaryContainer
                    opacity: 0.78
                    font.family: Theme.uiFont
                    font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.16))
                    font.weight: Font.Bold
                    renderType: Text.QtRendering
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.cpuPct + "%"
                    color: ThemeState.m3onPrimaryContainer
                    font.family: Theme.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: Math.max(11, Math.round(root.iconUnit * 0.27))
                    font.weight: Font.Bold
                    renderType: Text.QtRendering
                }
            }
        }

        Rectangle {
            width: (parent.width - parent.spacing) * 0.48
            height: parent.height
            radius: Math.max(10, Math.round(height * 0.34))
            color: ThemeState.m3tertiaryContainer

            Column {
                anchors.centerIn: parent
                spacing: 0
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.tempC > 0 ? (root.tempC + "°C") : "RAM"
                    color: ThemeState.m3onTertiaryContainer
                    opacity: 0.80
                    font.family: Theme.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.16))
                    font.weight: Font.Bold
                    renderType: Text.QtRendering
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.memPct + "%"
                    color: ThemeState.m3onTertiaryContainer
                    font.family: Theme.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: Math.max(11, Math.round(root.iconUnit * 0.27))
                    font.weight: Font.Bold
                    renderType: Text.QtRendering
                }
            }
        }
    }

    // 2. Compact 1x1 / Vertical
    Column {
        visible: root.vertical || root.spanUnits < 2
        anchors.centerIn: parent
        spacing: 1

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.cpuPct + "%"
            color: ThemeState.m3primary
            font.family: Theme.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(12, Math.round(root.iconUnit * 0.29))
            font.weight: Font.Bold
            renderType: Text.QtRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "CPU"
            color: Theme.textMuted
            font.family: Theme.uiFont
            font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.17))
            font.weight: Font.Bold
            renderType: Text.QtRendering
        }
    }
}
