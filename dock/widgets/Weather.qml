// widget: 天气
// span: 2
// desc: 实时天气 · 逐时与 7 日预报 · 城市搜索

import QtQuick
import ".."

Item {
    id: root

    property var dockView: null
    property bool vertical: false
    property int spanUnits: 2
    property int iconUnit: Config.iconSize
    property bool popupOpen: false

    readonly property var meta: WidgetService.currentMeta
    readonly property string tempText: WidgetService.weatherReady ? (WidgetService.currentTemp + "°") : "--°"
    readonly property string subText: {
        if (!WidgetService.weatherReady)
            return WidgetService.weatherLoading ? "更新中" : "点击刷新";
        if (spanUnits >= 3)
            return WidgetService.cityName + " · " + meta.label + " " + WidgetService.todayMax + "°/" + WidgetService.todayMin + "°";
        return meta.label + " " + WidgetService.todayMax + "°/" + WidgetService.todayMin + "°";
    }

    // 1. Horizontal 2x1 / 3x1 layout
    Row {
        visible: !root.vertical && root.spanUnits >= 2
        anchors.centerIn: parent
        spacing: Math.max(5, Math.round(root.iconUnit * 0.14))

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.meta.icon
            font.family: Theme.symbolFont
            font.pixelSize: Math.max(18, Math.round(root.iconUnit * 0.52))
            font.variableAxes: ({ "FILL": 1.0, "wght": 500, "GRAD": 0, "opsz": 24 })
            color: root.meta.tint
            renderType: Text.QtRendering
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0
            width: Math.max(36, root.width - Math.round(root.iconUnit * 0.86))

            Row {
                spacing: 4
                Text {
                    text: root.tempText
                    color: Theme.text
                    font.family: WidgetService.monoFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: Math.max(13, Math.round(root.iconUnit * 0.37))
                    font.weight: Font.Bold
                    lineHeight: 0.95
                    renderType: Text.QtRendering
                }
                Text {
                    visible: root.spanUnits >= 3 && WidgetService.weatherReady
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 1
                    text: WidgetService.cityName
                    color: Theme.textMuted
                    font.family: Theme.uiFont
                    font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.23))
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                    width: Math.max(24, parent.parent.width - 38)
                    renderType: Text.QtRendering
                }
            }

            Text {
                width: parent.width
                text: root.subText
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.215))
                font.weight: Font.Medium
                elide: Text.ElideRight
                renderType: Text.QtRendering
            }
        }
    }

    // 2. Vertical Dock 1x2 / 1x3 layout
    Column {
        visible: root.vertical && root.spanUnits >= 2
        anchors.centerIn: parent
        spacing: Math.max(2, Math.round(root.iconUnit * 0.05))
        width: parent.width - 6

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.meta.icon
            font.family: Theme.symbolFont
            font.pixelSize: Math.max(18, Math.round(root.iconUnit * 0.50))
            font.variableAxes: ({ "FILL": 1.0, "wght": 500, "GRAD": 0, "opsz": 24 })
            color: root.meta.tint
            renderType: Text.QtRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.tempText
            color: Theme.text
            font.family: WidgetService.monoFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(12, Math.round(root.iconUnit * 0.35))
            font.weight: Font.Bold
            lineHeight: 0.95
            renderType: Text.QtRendering
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: WidgetService.weatherReady ? root.meta.label : "天气"
            color: Theme.textMuted
            font.family: Theme.uiFont
            font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.21))
            font.weight: Font.Medium
            elide: Text.ElideRight
            renderType: Text.QtRendering
        }

        Text {
            visible: WidgetService.weatherReady
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: WidgetService.todayMax + "°/" + WidgetService.todayMin + "°"
            color: Theme.textMuted
            font.family: WidgetService.monoFont
            font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.19))
            elide: Text.ElideRight
            renderType: Text.QtRendering
        }
    }

    // 3. Compact 1x1 layout
    Column {
        visible: root.spanUnits === 1
        anchors.centerIn: parent
        spacing: 0

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.meta.icon
            font.family: Theme.symbolFont
            font.pixelSize: Math.max(14, Math.round(root.iconUnit * 0.42))
            font.variableAxes: ({ "FILL": 1.0, "wght": 500, "GRAD": 0, "opsz": 20 })
            color: root.meta.tint
            renderType: Text.QtRendering
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.tempText
            color: Theme.text
            font.family: WidgetService.monoFont
            font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.26))
            font.weight: Font.Bold
            renderType: Text.QtRendering
        }
    }
}
