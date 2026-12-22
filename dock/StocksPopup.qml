import QtQuick
import "../shared"

PopoverPlate {
    id: root

    property var dockView: null
    property bool opened: false

    width: 376
    height: 468
    radius: 22

    readonly property var activeQuote: StocksService.activeItem
    readonly property color activeColor: activeQuote ? StocksService.colorForPct(activeQuote.pct) : Theme.textMuted
    readonly property var activeHistory: {
        const sym = activeQuote ? activeQuote.symbol : "";
        return (sym && StocksService.historyMap[sym]) ? StocksService.historyMap[sym] : [];
    }
    readonly property real rangePos: {
        if (!activeQuote)
            return 0.5;
        const lo = Number(activeQuote.low);
        const hi = Number(activeQuote.high);
        const cur = Number(activeQuote.price);
        if (!isFinite(lo) || !isFinite(hi) || hi <= lo)
            return 0.5;
        return Math.max(0, Math.min(1, (cur - lo) / (hi - lo)));
    }
    readonly property var activeAlert: (activeQuote && StocksService.alertsMap[activeQuote.symbol]) ? StocksService.alertsMap[activeQuote.symbol] : null

    onOpenedChanged: {
        if (opened)
            StocksService.refresh();
    }
    onActiveHistoryChanged: sparkCanvas.requestPaint()
    onActiveColorChanged: sparkCanvas.requestPaint()

    HoverHandler {
        onHoveredChanged: {
            if (root.dockView)
                root.dockView.overWidget = hovered;
        }
    }

    Item {
        anchors.fill: parent
        anchors.margins: 16

        // 1. Native WeatherPopup-style Top Bar (32px pill buttons + Material Symbols)
        Item {
            id: headerBar
            width: parent.width
            height: 32

            Rectangle {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                height: 32
                width: titleRow.implicitWidth + 20
                radius: 11
                color: Theme.pillBg
                border.width: 1
                border.color: Theme.pillBorder

                Row {
                    id: titleRow
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "show_chart"
                        font.family: Theme.symbolFont
                        font.pixelSize: 16
                        color: root.activeColor
                        font.hintingPreference: Font.PreferNoHinting
                        renderType: Text.QtRendering
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "盯盘自选"
                        color: Theme.text
                        font.family: Theme.uiFont
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        font.hintingPreference: Font.PreferNoHinting
                        renderType: Text.QtRendering
                    }
                    Text {
                        visible: StocksService.source !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        text: (StocksService.source === "tencent" ? "腾讯" : "新浪") + (StocksService.updatedAt ? " · " + StocksService.updatedAt : "")
                        color: Theme.textMuted
                        font.family: WidgetService.monoFont
                        font.pixelSize: 10
                        font.hintingPreference: Font.PreferNoHinting
                        renderType: Text.QtRendering
                    }
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    width: 32
                    height: 32
                    radius: 10
                    color: StocksService.discreet
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.16 : 0.24)
                        : (discHover.hovered ? Theme.pillHover : Theme.pillBg)
                    border.width: 1
                    border.color: StocksService.discreet ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) : Theme.pillBorder

                    Text {
                        anchors.centerIn: parent
                        text: StocksService.discreet ? "visibility_off" : "visibility"
                        font.family: Theme.symbolFont
                        font.pixelSize: 16
                        color: StocksService.discreet ? Theme.accent : Theme.text
                        font.hintingPreference: Font.PreferNoHinting
                        renderType: Text.QtRendering
                    }

                    HoverHandler { id: discHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: StocksService.toggleDiscreet()
                    }
                }

                Rectangle {
                    width: 32
                    height: 32
                    radius: 10
                    color: refHover.hovered ? Theme.pillHover : Theme.pillBg
                    border.width: 1
                    border.color: Theme.pillBorder

                    Text {
                        anchors.centerIn: parent
                        text: "refresh"
                        font.family: Theme.symbolFont
                        font.pixelSize: 17
                        color: StocksService.loading ? Theme.accent : Theme.text
                        opacity: StocksService.loading ? 0.55 : 1.0
                        font.hintingPreference: Font.PreferNoHinting
                        renderType: Text.QtRendering
                    }

                    HoverHandler { id: refHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: StocksService.refresh()
                    }
                }
            }
        }

        Column {
            anchors.top: headerBar.bottom
            anchors.topMargin: 10
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: 10

            // 2. Hero Quote Card
            Rectangle {
                visible: !!root.activeQuote
                width: parent.width
                height: 122
                radius: 16
                color: Theme.cardBg
                border.width: 1
                border.color: Theme.cardBorder

                Column {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 6

                    Item {
                        width: parent.width
                        height: 38

                        Column {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Row {
                                spacing: 6
                                Text {
                                    text: root.activeQuote ? (StocksService.discreet ? "自选标的" : root.activeQuote.name) : ""
                                    color: Theme.text
                                    font.family: Theme.uiFont
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    font.hintingPreference: Font.PreferNoHinting
                                    renderType: Text.QtRendering
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: !StocksService.discreet && !!root.activeQuote
                                    text: root.activeQuote ? root.activeQuote.symbol : ""
                                    color: Theme.textMuted
                                    font.family: WidgetService.monoFont
                                    font.pixelSize: 10
                                }
                            }

                            Row {
                                spacing: 7
                                RollingDigits {
                                    visible: !StocksService.discreet
                                    text: root.activeQuote ? StocksService.formatPrice(root.activeQuote.price) : "--"
                                    color: Theme.text
                                    font: Qt.font({ family: WidgetService.monoFont, pixelSize: 19, weight: Font.Bold })
                                }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: pctLbl.implicitWidth + 12
                                    height: 20
                                    radius: 10
                                    color: Qt.rgba(root.activeColor.r, root.activeColor.g, root.activeColor.b, 0.14)

                                    Text {
                                        id: pctLbl
                                        anchors.centerIn: parent
                                        text: root.activeQuote ? StocksService.formatPct(root.activeQuote.pct) : "--"
                                        color: root.activeColor
                                        font.family: WidgetService.monoFont
                                        font.features: ({ "tnum": 1 })
                                        font.pixelSize: 11
                                        font.weight: Font.Bold
                                        font.hintingPreference: Font.PreferNoHinting
                                        renderType: Text.QtRendering
                                    }
                                }
                            }
                        }

                        // Alert pill
                        Rectangle {
                            anchors.right: parent.right
                            anchors.top: parent.top
                            height: 26
                            width: alertRow.implicitWidth + 14
                            radius: 9
                            color: root.activeAlert
                                ? Qt.rgba(root.activeColor.r, root.activeColor.g, root.activeColor.b, 0.14)
                                : (alertHover.hovered ? Theme.pillHover : Theme.pillBg)
                            border.width: 1
                            border.color: root.activeAlert
                                ? Qt.rgba(root.activeColor.r, root.activeColor.g, root.activeColor.b, 0.32)
                                : Theme.pillBorder

                            Row {
                                id: alertRow
                                anchors.centerIn: parent
                                spacing: 4
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.activeAlert ? "notifications_active" : "notifications_none"
                                    font.family: Theme.symbolFont
                                    font.pixelSize: 14
                                    color: root.activeAlert ? root.activeColor : Theme.textMuted
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.activeAlert ? ("±" + root.activeAlert.pctAbs.toFixed(1) + "%") : "提醒"
                                    color: root.activeAlert ? root.activeColor : Theme.textMuted
                                    font.family: Theme.uiFont
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    font.hintingPreference: Font.PreferNoHinting
                                    renderType: Text.QtRendering
                                }
                            }

                            HoverHandler { id: alertHover; cursorShape: Qt.PointingHandCursor }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    if (root.activeQuote)
                                        StocksService.cycleAlert(root.activeQuote.symbol);
                                }
                            }
                        }
                    }

                    // Sparkline with soft gradient fill
                    Canvas {
                        id: sparkCanvas
                        width: parent.width
                        height: 32
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const pts = root.activeHistory;
                            const col = root.activeColor;
                            if (!pts || pts.length < 2) {
                                ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, 0.28);
                                ctx.lineWidth = 1.4;
                                ctx.setLineDash([4, 4]);
                                ctx.beginPath();
                                ctx.moveTo(0, height * 0.5);
                                ctx.lineTo(width, height * 0.5);
                                ctx.stroke();
                                ctx.setLineDash([]);
                                return;
                            }
                            let lo = pts[0], hi = pts[0];
                            for (let i = 1; i < pts.length; i++) {
                                if (pts[i] < lo) lo = pts[i];
                                if (pts[i] > hi) hi = pts[i];
                            }
                            const span = Math.max(0.001, hi - lo);
                            const grad = ctx.createLinearGradient(0, 0, 0, height);
                            grad.addColorStop(0, Qt.rgba(col.r, col.g, col.b, 0.24));
                            grad.addColorStop(1, Qt.rgba(col.r, col.g, col.b, 0.0));

                            ctx.beginPath();
                            for (let i = 0; i < pts.length; i++) {
                                const x = (i / (pts.length - 1)) * width;
                                const y = height - 4 - ((pts[i] - lo) / span) * (height - 8);
                                if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                            }
                            ctx.strokeStyle = col;
                            ctx.lineWidth = 1.8;
                            ctx.lineJoin = "round";
                            ctx.lineCap = "round";
                            ctx.stroke();

                            ctx.lineTo(width, height);
                            ctx.lineTo(0, height);
                            ctx.closePath();
                            ctx.fillStyle = grad;
                            ctx.fill();
                        }
                    }

                    // Intraday Range Bar
                    Column {
                        width: parent.width
                        spacing: 3

                        Item {
                            width: parent.width
                            height: 8

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 3.5
                                radius: 1.75
                                color: Theme.track
                            }
                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                color: root.activeColor
                                border.width: 1.5
                                border.color: "#FFFFFF"
                                x: Math.max(0, Math.min(parent.width - width, root.rangePos * (parent.width - width)))
                            }
                        }

                        Item {
                            width: parent.width
                            height: 12

                            Text {
                                anchors.left: parent.left
                                text: root.activeQuote ? ("低 " + StocksService.formatPrice(root.activeQuote.low)) : ""
                                color: Theme.textMuted
                                font.family: WidgetService.monoFont
                                font.pixelSize: 10
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "日内区间"
                                color: Theme.textMuted
                                font.family: Theme.uiFont
                                font.pixelSize: 10
                            }
                            Text {
                                anchors.right: parent.right
                                text: root.activeQuote ? ("高 " + StocksService.formatPrice(root.activeQuote.high)) : ""
                                color: Theme.textMuted
                                font.family: WidgetService.monoFont
                                font.pixelSize: 10
                            }
                        }
                    }
                }
            }

            // 3. Add symbol input
            Rectangle {
                width: parent.width
                height: 34
                radius: 11
                color: Theme.pillBg
                border.width: 1
                border.color: symInput.activeFocus ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.50) : Theme.pillBorder

                Text {
                    id: addIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: "search"
                    font.family: Theme.symbolFont
                    font.pixelSize: 16
                    color: Theme.textMuted
                }

                TextInput {
                    id: symInput
                    anchors.left: addIcon.right
                    anchors.leftMargin: 6
                    anchors.right: addBtn.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.text
                    font.family: WidgetService.monoFont
                    font.pixelSize: 12
                    clip: true
                    onAccepted: {
                        StocksService.addSymbol(text);
                        text = "";
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "添加代码（如 600519 / hk00700 / NVDA）"
                        color: Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                        visible: symInput.text === "" && !symInput.activeFocus
                    }
                }

                Rectangle {
                    id: addBtn
                    width: 26
                    height: 26
                    radius: 8
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.accent

                    Text {
                        anchors.centerIn: parent
                        text: "add"
                        font.family: Theme.symbolFont
                        font.pixelSize: 16
                        color: "#FFFFFF"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            StocksService.addSymbol(symInput.text);
                            symInput.text = "";
                        }
                    }
                }
            }

            // 4. Watchlist
            ListView {
                width: parent.width
                height: Math.max(80, parent.height - (root.activeQuote ? 176 : 44))
                clip: true
                spacing: 6
                model: StocksService.items

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool isActive: modelData.symbol === StocksService.activeSymbol
                    readonly property color pctCol: StocksService.colorForPct(modelData.pct)

                    width: ListView.view.width
                    height: 46
                    radius: 12
                    color: isActive
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.11 : 0.18)
                        : (rowHover.hovered ? Theme.cardHover : Theme.cardBg)
                    border.width: 1
                    border.color: isActive
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                        : (rowHover.hovered ? Theme.cardHoverBorder : Theme.cardBorder)

                    HoverHandler { id: rowHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: StocksService.setActiveSymbol(modelData.symbol)
                    }

                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: modelData.name || modelData.symbol
                            color: Theme.text
                            font.family: Theme.uiFont
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            font.hintingPreference: Font.PreferNoHinting
                            renderType: Text.QtRendering
                        }

                        Text {
                            text: modelData.symbol + (isActive ? " · 胶囊显示" : "")
                            color: isActive ? Theme.accent : Theme.textMuted
                            font.family: WidgetService.monoFont
                            font.pixelSize: 10
                        }
                    }

                    Row {
                        anchors.right: delBtn.left
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        RollingDigits {
                            anchors.verticalCenter: parent.verticalCenter
                            text: StocksService.formatPrice(modelData.price)
                            color: Theme.text
                            font: Qt.font({ family: WidgetService.monoFont, pixelSize: 12, weight: Font.DemiBold })
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 60
                            height: 22
                            radius: 8
                            color: Qt.rgba(pctCol.r, pctCol.g, pctCol.b, Theme.glassLight ? 0.13 : 0.22)

                            Text {
                                anchors.centerIn: parent
                                text: StocksService.formatPct(modelData.pct)
                                color: pctCol
                                font.family: WidgetService.monoFont
                                font.features: ({ "tnum": 1 })
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                font.hintingPreference: Font.PreferNoHinting
                                renderType: Text.QtRendering
                            }
                        }
                    }

                    Rectangle {
                        id: delBtn
                        width: 22
                        height: 22
                        radius: 8
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        color: delHover.hovered ? Theme.dangerTint : "transparent"
                        visible: StocksService.symbols.length > 1
                        opacity: (rowHover.hovered || delHover.hovered) ? 1.0 : 0.35

                        Text {
                            anchors.centerIn: parent
                            text: "close"
                            font.family: Theme.symbolFont
                            font.pixelSize: 14
                            color: delHover.hovered ? Theme.danger : Theme.textMuted
                        }

                        HoverHandler { id: delHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: StocksService.removeSymbol(modelData.symbol)
                        }
                    }
                }
            }
        }
    }
}
