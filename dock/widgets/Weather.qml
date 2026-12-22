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
        anchors.fill: parent
        anchors.leftMargin: Math.max(8, Math.round(root.iconUnit * 0.16))
        anchors.rightMargin: Math.max(8, Math.round(root.iconUnit * 0.14))
        spacing: Math.max(6, Math.round(root.iconUnit * 0.14))

        Rectangle {
            readonly property int iconBox: Math.max(26, Math.round(root.iconUnit * 0.68))
            width: iconBox
            height: iconBox
            radius: Math.round(iconBox * 0.34)
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.rgba(Qt.color(root.meta.tint).r, Qt.color(root.meta.tint).g, Qt.color(root.meta.tint).b, Theme.glassLight ? 0.12 : 0.18)

            Text {
                anchors.centerIn: parent
                text: root.meta.icon
                font.family: Theme.symbolFont
                font.pixelSize: Math.max(17, Math.round(root.iconUnit * 0.44))
                font.variableAxes: ({ "FILL": 1.0, "wght": 500, "GRAD": 0, "opsz": 24 })
                color: root.meta.tint
                renderType: Text.QtRendering
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            width: Math.max(36, parent.width - Math.max(26, Math.round(root.iconUnit * 0.68)) - parent.spacing)

            Row {
                width: parent.width
                spacing: 4
                Text {
                    id: tempLabel
                    text: root.tempText
                    color: Theme.text
                    font.family: WidgetService.monoFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: Math.max(13, Math.round(root.iconUnit * 0.36))
                    font.weight: Font.Bold
                    lineHeight: 0.96
                    renderType: Text.QtRendering
                }
                Text {
                    visible: root.spanUnits >= 3 && WidgetService.weatherReady
                    anchors.baseline: tempLabel.baseline
                    text: WidgetService.cityName
                    color: Theme.textMuted
                    font.family: Theme.uiFont
                    font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.22))
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                    width: Math.max(20, parent.width - tempLabel.implicitWidth - 4)
                    renderType: Text.QtRendering
                }
            }

            Text {
                width: parent.width
                text: root.subText
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.205))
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
