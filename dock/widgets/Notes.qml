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
    readonly property string mainLine: pinned
        ? String(pinned.text || "").split("\n")[0]
        : (pending > 0 ? (pending + " 项待办") : "随手记")
    readonly property string subLine: pinned
        ? (pending > 0 ? ("置顶 · 另有 " + pending + " 项待办") : "已置顶")
        : (NotesService.totalCount > 0 ? ("共 " + NotesService.totalCount + " 条记录") : "点击新增记录")

    // 1. Horizontal 2x1 / 3x1 layout
    Row {
        visible: !root.vertical && root.spanUnits >= 2
        anchors.fill: parent
        anchors.leftMargin: Math.max(8, Math.round(root.iconUnit * 0.16))
        anchors.rightMargin: Math.max(8, Math.round(root.iconUnit * 0.14))
        spacing: Math.max(6, Math.round(root.iconUnit * 0.14))

        Rectangle {
            readonly property int iconBox: Math.max(26, Math.round(root.iconUnit * 0.66))
            width: iconBox
            height: iconBox
            radius: Math.round(iconBox * 0.34)
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.13 : 0.22)
            border.width: 1
            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.20 : 0.30)

            Text {
                anchors.centerIn: parent
                text: root.pinned ? "push_pin" : "task_alt"
                font.family: Theme.symbolFont
                font.pixelSize: Math.max(14, Math.round(parent.width * 0.54))
                color: Theme.accent
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(1, parent.width - Math.max(26, Math.round(root.iconUnit * 0.66)) - parent.spacing)
            spacing: 1

            FadeText {
                width: parent.width
                elide: Text.ElideRight
                text: root.mainLine
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: Math.max(11, Math.round(root.iconUnit * 0.25))
                font.weight: Font.DemiBold
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }

            FadeText {
                width: parent.width
                elide: Text.ElideRight
                text: root.subLine
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.20))
                font.weight: Font.Medium
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }
    }

    // 2. Compact 1x1 / Minimal layout
    Column {
        visible: root.vertical || root.spanUnits < 2
        anchors.centerIn: parent
        spacing: 1

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.pinned ? "push_pin" : "task_alt"
            font.family: Theme.symbolFont
            font.pixelSize: Math.max(14, Math.round(root.iconUnit * 0.34))
            color: Theme.accent
            font.hintingPreference: Font.PreferNoHinting
            renderType: Text.QtRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.pending > 0 ? String(root.pending) : "记"
            color: root.pending > 0 ? Theme.accent : Theme.textMuted
            font.family: WidgetService.monoFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.20))
            font.weight: Font.DemiBold
            font.hintingPreference: Font.PreferNoHinting
            renderType: Text.QtRendering
        }
    }
}
