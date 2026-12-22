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

    readonly property bool hasNewSelection: TranslateService.hasPendingSelection && TranslateService.selectionText !== ""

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
            color: root.hasNewSelection
                ? Theme.accent
                : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.13 : 0.22)
            border.width: 1
            border.color: root.hasNewSelection
                ? Theme.accent
                : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.20 : 0.30)

            Text {
                anchors.centerIn: parent
                text: "translate"
                font.family: Theme.symbolFont
                font.pixelSize: Math.max(14, Math.round(parent.width * 0.54))
                color: root.hasNewSelection ? "#FFFFFF" : Theme.accent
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
                text: root.hasNewSelection ? "点击翻译选区" : "划词翻译"
                color: root.hasNewSelection ? Theme.accent : Theme.text
                font.family: Theme.uiFont
                font.pixelSize: Math.max(11, Math.round(root.iconUnit * 0.25))
                font.weight: Font.DemiBold
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: TranslateService.selectionText !== "" ? TranslateService.selectionText.replace(/\s+/g, " ") : "选中文字自动取词"
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.20))
                font.weight: Font.Medium
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }
    }

    // 2. Compact 1x1 / Minimal layout (default)
    Item {
        visible: root.vertical || root.spanUnits < 2
        anchors.fill: parent

        Rectangle {
            id: badgeBox
            anchors.centerIn: parent
            readonly property int sz: Math.max(26, Math.round(root.iconUnit * 0.66))
            width: sz
            height: sz
            radius: Math.round(sz * 0.34)
            color: root.hasNewSelection
                ? Theme.accent
                : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.13 : 0.22)
            border.width: 1
            border.color: root.hasNewSelection
                ? Theme.accent
                : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.20 : 0.30)

            Text {
                anchors.centerIn: parent
                text: "translate"
                font.family: Theme.symbolFont
                font.pixelSize: Math.max(14, Math.round(badgeBox.sz * 0.54))
                color: root.hasNewSelection ? "#FFFFFF" : Theme.accent
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }

        Rectangle {
            visible: root.hasNewSelection
            width: 7
            height: 7
            radius: 3.5
            color: Theme.danger
            border.width: 1.5
            border.color: Theme.popoverTop
            anchors.top: badgeBox.top
            anchors.right: badgeBox.right
            anchors.topMargin: -1
            anchors.rightMargin: -1
        }
    }
}
