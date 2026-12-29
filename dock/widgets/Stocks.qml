// widget: 盯盘
// span: 2
// minSpan: 1
// priority: 45
// popup: StocksPopup.qml
// desc: A股/港股/美股混合自选 · 低调模式 · 腾讯/新浪双源回退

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

    readonly property var quote: StocksService.activeItem
    readonly property real pct: quote ? Number(quote.pct) : 0
    readonly property color quoteColor: quote ? StocksService.colorForPct(pct) : Theme.textMuted
    readonly property string pctText: quote ? StocksService.formatPct(pct) : "--%"
    readonly property string priceText: quote ? StocksService.formatPrice(quote.price) : "--"
    readonly property string shortName: quote ? (StocksService.discreet ? "低调行情" : String(quote.name || quote.symbol)) : "盯盘"

    // 1. Horizontal 2x1 / 3x1: Razor-clean financial ticker typography
    Column {
        visible: !root.vertical && root.spanUnits >= 2
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Math.max(9, Math.round(root.iconUnit * 0.22))
        anchors.rightMargin: Math.max(9, Math.round(root.iconUnit * 0.22))
        spacing: 0

        Row {
            width: parent.width
            spacing: 4

            FadeText {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(24, parent.width - pctTxt.implicitWidth - 4)
                elide: Text.ElideRight
                text: root.shortName
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.195))
                font.weight: Font.Medium
                lineHeight: 1.05
                renderType: Text.QtRendering
            }

            Text {
                id: pctTxt
                anchors.verticalCenter: parent.verticalCenter
                text: root.pctText
                color: StocksService.discreet ? Theme.textMuted : root.quoteColor
                font.family: Theme.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.195))
                font.weight: Font.Bold
                lineHeight: 1.05
                renderType: Text.QtRendering
            }
        }

        Row {
            width: parent.width
            spacing: 4

            RollingDigits {
                visible: !StocksService.discreet && root.quote !== null
                text: root.priceText
                color: Theme.text
                font: Qt.font({
                    family: Theme.uiFont,
                    pixelSize: Math.max(13, Math.round(root.iconUnit * 0.34)),
                    weight: Font.Bold
                })
            }

            Text {
                visible: StocksService.discreet || root.quote === null
                text: StocksService.discreet ? "低调模式" : "--"
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: Math.max(11, Math.round(root.iconUnit * 0.27))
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
            text: root.pct > 0.0001 ? "north_east" : (root.pct < -0.0001 ? "south_east" : "remove")
            font.family: Theme.symbolFont
            font.pixelSize: Math.max(14, Math.round(root.iconUnit * 0.34))
            color: StocksService.discreet ? Theme.textMuted : root.quoteColor
            renderType: Text.QtRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.quote ? ((root.pct > 0 ? "+" : "") + root.pct.toFixed(1) + "%") : "--"
            color: StocksService.discreet ? Theme.textMuted : root.quoteColor
            font.family: Theme.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.20))
            font.weight: Font.Bold
            renderType: Text.QtRendering
        }
    }
}
