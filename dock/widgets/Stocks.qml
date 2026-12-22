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

    // 1. Horizontal 2x1 / 3x1 layout (matches Weather/Clock native proportions)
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
            color: Qt.rgba(root.quoteColor.r, root.quoteColor.g, root.quoteColor.b, Theme.glassLight ? 0.13 : 0.22)
            border.width: 1
            border.color: Qt.rgba(root.quoteColor.r, root.quoteColor.g, root.quoteColor.b, Theme.glassLight ? 0.20 : 0.30)

            Text {
                anchors.centerIn: parent
                text: root.pct > 0.0001 ? "trending_up" : (root.pct < -0.0001 ? "trending_down" : "trending_flat")
                font.family: Theme.symbolFont
                font.pixelSize: Math.max(15, Math.round(parent.width * 0.56))
                color: root.quoteColor
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(1, parent.width - Math.max(26, Math.round(root.iconUnit * 0.66)) - parent.spacing)
            spacing: 1

            Row {
                spacing: 4
                width: parent.width

                RollingDigits {
                    visible: !StocksService.discreet && root.quote !== null
                    text: root.priceText
                    color: Theme.text
                    font: Qt.font({
                        family: WidgetService.monoFont,
                        pixelSize: Math.max(12, Math.round(root.iconUnit * 0.29)),
                        weight: Font.Bold
                    })
                }

                Text {
                    visible: StocksService.discreet || root.quote === null
                    text: root.pctText
                    color: root.quoteColor
                    font.family: WidgetService.monoFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: Math.max(12, Math.round(root.iconUnit * 0.29))
                    font.weight: Font.Bold
                    font.hintingPreference: Font.PreferNoHinting
                    renderType: Text.QtRendering
                }
            }

            FadeText {
                width: parent.width
                elide: Text.ElideRight
                text: StocksService.discreet ? "低调模式" : (root.shortName + " · " + root.pctText)
                color: StocksService.discreet ? Theme.textMuted : root.quoteColor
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
            text: root.pct > 0.0001 ? "trending_up" : (root.pct < -0.0001 ? "trending_down" : "trending_flat")
            font.family: Theme.symbolFont
            font.pixelSize: Math.max(14, Math.round(root.iconUnit * 0.36))
            color: root.quoteColor
            font.hintingPreference: Font.PreferNoHinting
            renderType: Text.QtRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.quote ? ((root.pct > 0 ? "+" : "") + root.pct.toFixed(1) + "%") : "--"
            color: root.quoteColor
            font.family: WidgetService.monoFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.19))
            font.weight: Font.DemiBold
            font.hintingPreference: Font.PreferNoHinting
            renderType: Text.QtRendering
        }
    }
}
