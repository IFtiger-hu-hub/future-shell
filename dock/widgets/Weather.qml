// widget: 天气
// span: 2
// minSpan: 1
// priority: 60
// popup: WeatherPopup.qml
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
    readonly property string tempText: WidgetService.weatherReady ? (Math.round(WidgetService.currentTemp) + "°") : "--°"
    readonly property string rangeText: WidgetService.weatherReady
        ? (Math.round(WidgetService.todayMin) + "°/" + Math.round(WidgetService.todayMax) + "°")
        : (WidgetService.weatherLoading ? "更新中" : "刷新")

    // 1. Horizontal 2x1 / 3x1: Open crisp weather glyph + bold hero temp + clean right meta (zero boxy container)
    Row {
        visible: !root.vertical && root.spanUnits >= 2
        anchors.centerIn: parent
        spacing: Math.max(6, Math.round(root.iconUnit * 0.14))

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(26, Math.round(root.iconUnit * 0.56))
            height: width
            radius: width * 0.5
            color: Theme.m3primaryContainer

            Text {
                anchors.centerIn: parent
                text: root.meta.icon
                font.family: Theme.symbolFont
                font.pixelSize: Math.max(16, Math.round(root.iconUnit * 0.36))
                font.variableAxes: ({ "FILL": 1.0, "wght": 500, "GRAD": 0, "opsz": 24 })
                color: root.meta.tint
                renderType: Text.QtRendering
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.tempText
            color: Theme.text
            font.family: Theme.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(15, Math.round(root.iconUnit * 0.42))
            font.weight: Font.Bold
            lineHeight: 0.92
            renderType: Text.QtRendering
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            Text {
                text: WidgetService.weatherReady
                    ? (root.spanUnits >= 3 ? (WidgetService.cityName + " · " + root.meta.label) : root.meta.label)
                    : "天气"
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.21))
                font.weight: Font.DemiBold
                lineHeight: 1.05
                elide: Text.ElideRight
                maximumLineCount: 1
                renderType: Text.QtRendering
            }

            Text {
                text: root.rangeText
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.19))
                font.weight: Font.Medium
                lineHeight: 1.05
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
            font.pixelSize: Math.max(18, Math.round(root.iconUnit * 0.48))
            font.variableAxes: ({ "FILL": 1.0, "wght": 500, "GRAD": 0, "opsz": 24 })
            color: root.meta.tint
            renderType: Text.QtRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.tempText
            color: Theme.text
            font.family: Theme.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(13, Math.round(root.iconUnit * 0.36))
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
            font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.20))
            font.weight: Font.Medium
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
            font.family: Theme.uiFont
            font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.26))
            font.weight: Font.Bold
            renderType: Text.QtRendering
        }
    }
}
