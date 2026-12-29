// widget: 随手记
// span: 2
// minSpan: 1
// priority: 70
// popup: NotesPopup.qml
// desc: 便签与待办合一 · 置顶到胶囊 · SQLite 本地保存

import QtQuick
import ".."
import "../../shared"

Item {
    id: root

    property var dockView: null
    property bool vertical: false
    property int spanUnits: 2
    property int iconUnit: Config.iconSize
    property bool popupOpen: false

    readonly property var pinned: NotesService.pinnedItem
    readonly property int pending: NotesService.pendingTodoCount
    readonly property color noteAccent: root.pinned
        ? (Theme.glassLight ? "#B45309" : "#FBBF24")
        : Theme.accent
    readonly property string mainLine: pinned
        ? String(pinned.text || "").split("\n")[0]
        : (pending > 0 ? (pending + " 项待办") : "随手记")
    readonly property string subLine: pinned
        ? (pending > 0 ? ("置顶 · " + pending + " 待办") : "置顶便签")
        : (NotesService.totalCount > 0 ? ("共 " + NotesService.totalCount + " 条") : "点击速记")

    // 1. Horizontal 2x1 / 3x1: Clean editorial icon + 2-line hierarchy + crisp monochrome count pill
    Row {
        visible: !root.vertical && root.spanUnits >= 2
        anchors.fill: parent
        anchors.leftMargin: Math.max(9, Math.round(root.iconUnit * 0.20))
        anchors.rightMargin: Math.max(9, Math.round(root.iconUnit * 0.18))
        spacing: Math.max(6, Math.round(root.iconUnit * 0.14))

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.pinned ? "push_pin" : "check_circle"
            font.family: Theme.symbolFont
            font.pixelSize: Math.max(16, Math.round(root.iconUnit * 0.42))
            font.variableAxes: ({ "FILL": 1.0, "wght": 500, "GRAD": 0, "opsz": 20 })
            color: root.noteAccent
            renderType: Text.QtRendering
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(24, parent.width - Math.max(16, Math.round(root.iconUnit * 0.42)) - parent.spacing - (countChip.visible ? (countChip.width + parent.spacing) : 0))
            spacing: 0

            FadeText {
                width: parent.width
                elide: Text.ElideRight
                text: root.mainLine
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: Math.max(10, Math.round(root.iconUnit * 0.255))
                font.weight: Font.Bold
                lineHeight: 1.05
                renderType: Text.QtRendering
            }

            FadeText {
                width: parent.width
                elide: Text.ElideRight
                text: root.subLine
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.19))
                font.weight: Font.Medium
                lineHeight: 1.05
                renderType: Text.QtRendering
            }
        }

        Rectangle {
            id: countChip
            visible: root.pending > 0
            anchors.verticalCenter: parent.verticalCenter
            height: Math.max(18, Math.round(root.iconUnit * 0.38))
            width: Math.max(height, countTxt.implicitWidth + 10)
            radius: height * 0.5
            color: Theme.m3primary

            Text {
                id: countTxt
                anchors.centerIn: parent
                text: String(root.pending)
                color: Theme.m3onPrimary
                font.family: Theme.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.20))
                font.weight: Font.Bold
                renderType: Text.QtRendering
            }
        }
    }

    // 2. Compact 1x1 / Vertical layout
    Column {
        visible: root.vertical || root.spanUnits < 2
        anchors.centerIn: parent
        spacing: 1

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.pinned ? "push_pin" : "check_circle"
            font.family: Theme.symbolFont
            font.pixelSize: Math.max(14, Math.round(root.iconUnit * 0.36))
            font.variableAxes: ({ "FILL": 1.0, "wght": 500, "GRAD": 0, "opsz": 20 })
            color: root.noteAccent
            renderType: Text.QtRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.pending > 0 ? String(root.pending) : "记"
            color: root.pending > 0 ? Theme.text : Theme.textMuted
            font.family: Theme.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.21))
            font.weight: Font.Bold
            renderType: Text.QtRendering
        }
    }
}
