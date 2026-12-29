// widget: 翻译
// span: 1
// minSpan: 1
// priority: 40
// popup: TranslatePopup.qml
// desc: 划词取词监听（不污染剪贴板）· 点击才发请求翻译

import QtQuick
import ".."
import "../../shared"

Item {
    id: root

    property var dockView: null
    property bool vertical: false
    property int spanUnits: 1
    property int iconUnit: Config.iconSize
    property bool popupOpen: false
    property real tileRadius: Math.min(height * 0.5, Math.max(16, Math.round(iconUnit * 0.38)))
    property bool tileHovered: false

    readonly property bool hasNewSelection: TranslateService.hasPendingSelection && TranslateService.selectionText !== ""
    readonly property color inkBg: Theme.m3primary
    readonly property color inkFg: Theme.m3onPrimary
    readonly property bool highlightActive: hasNewSelection && !popupOpen

    // Driven directly onto WidgetHost's rounded `tileCard` (zero unclipped sharp corners, zero halo)
    readonly property bool hasCustomBg: highlightActive
    readonly property color customBgColor: tileHovered ? Qt.lighter(inkBg, 1.06) : inkBg

    // 1. Horizontal 2x1 / 3x1 layout
    Row {
        visible: !root.vertical && root.spanUnits >= 2
        anchors.fill: parent
        anchors.leftMargin: Math.max(9, Math.round(root.iconUnit * 0.20))
        anchors.rightMargin: Math.max(9, Math.round(root.iconUnit * 0.18))
        spacing: Math.max(6, Math.round(root.iconUnit * 0.14))

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "translate"
            font.family: Theme.symbolFont
            font.pixelSize: Math.max(16, Math.round(root.iconUnit * 0.42))
            color: root.highlightActive ? root.inkFg : Theme.accent
            renderType: Text.QtRendering
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(1, parent.width - Math.max(16, Math.round(root.iconUnit * 0.42)) - parent.spacing)
            spacing: 0

            FadeText {
                width: parent.width
                elide: Text.ElideRight
                text: root.hasNewSelection ? "点击翻译" : "划词翻译"
                color: root.highlightActive ? root.inkFg : Theme.text
                font.family: Theme.uiFont
                font.pixelSize: Math.max(10, Math.round(root.iconUnit * 0.255))
                font.weight: Font.Bold
                lineHeight: 1.05
                renderType: Text.QtRendering
            }

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: TranslateService.selectionText !== "" ? TranslateService.selectionText.replace(/\s+/g, " ") : "选中文字取词"
                color: root.highlightActive ? Qt.rgba(root.inkFg.r, root.inkFg.g, root.inkFg.b, 0.78) : Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.19))
                font.weight: Font.Medium
                lineHeight: 1.05
                renderType: Text.QtRendering
            }
        }
    }

    // 2. Compact 1x1 / Vertical layout
    Item {
        visible: root.vertical || root.spanUnits < 2
        anchors.fill: parent

        Text {
            anchors.centerIn: parent
            text: "translate"
            font.family: Theme.symbolFont
            font.pixelSize: Math.max(17, Math.round(root.iconUnit * 0.45))
            color: root.highlightActive ? root.inkFg : Theme.text
            renderType: Text.QtRendering
        }

        Rectangle {
            visible: root.hasNewSelection
            width: 6
            height: 6
            radius: 3
            color: root.highlightActive ? root.inkFg : Theme.accent
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 6
            anchors.rightMargin: 6
        }
    }
}
