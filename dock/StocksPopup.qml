import QtQuick
import "../shared"

PopoverPlate {
    id: root

    property var dockView: null
    property bool opened: false

    readonly property int baseWidth: 380
    readonly property int baseHeight: 478
    readonly property int minPopupWidth: 330
    readonly property int minPopupHeight: 380
    property real overrideWidth: 0
    property real overrideHeight: 0

    width: overrideWidth > 0 ? overrideWidth : baseWidth
    height: overrideHeight > 0 ? overrideHeight : baseHeight
    radius: 26

    readonly property color hairlineCol: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.075) : Qt.rgba(1, 1, 1, 0.09)
    readonly property color ringOutline: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.13) : Qt.rgba(1, 1, 1, 0.16)
    readonly property color inkBg: Theme.glassLight ? "#14161A" : "#F5F7FA"
    readonly property color inkFg: Theme.glassLight ? "#FFFFFF" : "#111317"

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
        anchors.margins: 20

        // 1. Clean Editorial Eyebrow Header + Circular Outline Actions
        Item {
            id: headerBar
            width: parent.width
            height: 30

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "盯盘自选"
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 14
                    font.weight: Font.Bold
                    renderType: Text.QtRendering
                }

                Text {
                    visible: StocksService.source !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: (StocksService.source === "tencent" ? "腾讯" : "新浪") + (StocksService.updatedAt ? " · " + StocksService.updatedAt : "")
                    color: Theme.textMuted
                    font.family: Theme.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 11
                    renderType: Text.QtRendering
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    width: 30
                    height: 30
                    radius: 15
                    color: StocksService.discreet ? root.inkBg : (discHover.hovered ? Theme.wellInCard : "transparent")
                    border.width: StocksService.discreet ? 0 : 1
                    border.color: root.ringOutline

                    Text {
                        anchors.centerIn: parent
                        text: StocksService.discreet ? "visibility_off" : "visibility"
                        font.family: Theme.symbolFont
                        font.pixelSize: 15
                        color: StocksService.discreet ? root.inkFg : Theme.text
                        renderType: Text.QtRendering
                    }

                    HoverHandler { id: discHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: StocksService.toggleDiscreet()
                    }
                }

                Rectangle {
                    width: 30
                    height: 30
                    radius: 15
                    color: refHover.hovered ? Theme.wellInCard : "transparent"
                    border.width: 1
                    border.color: root.ringOutline

                    Text {
                        anchors.centerIn: parent
                        text: "refresh"
                        font.family: Theme.symbolFont
                        font.pixelSize: 16
                        color: StocksService.loading ? Theme.accent : Theme.text
                        opacity: StocksService.loading ? 0.55 : 1.0
                        renderType: Text.QtRendering
                    }

                    HoverHandler { id: refHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: StocksService.refresh()
                    }
                }

                WidgetPinButton {
                    dockView: root.dockView
                    buttonSize: 30
                }
            }
        }

        Column {
            anchors.top: headerBar.bottom
            anchors.topMargin: 14
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: 12

            // 2. Hero Quote directly on canvas (no nested box)
            Column {
                visible: !!root.activeQuote
                width: parent.width
                spacing: 10

                Item {
                    width: parent.width
                    height: 54

                    Column {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Row {
                            spacing: 6
                            Text {
                                text: root.activeQuote ? (StocksService.discreet ? "自选标的" : root.activeQuote.name) : ""
                                color: Theme.textMuted
                                font.family: Theme.uiFont
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                renderType: Text.QtRendering
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !StocksService.discreet && !!root.activeQuote
                                text: root.activeQuote ? root.activeQuote.symbol : ""
                                color: Theme.textMuted
                                opacity: 0.72
                                font.family: Theme.uiFont
                                font.features: ({ "tnum": 1 })
                                font.pixelSize: 11
                            }
                        }

                        Row {
                            spacing: 10
                            RollingDigits {
                                visible: !StocksService.discreet
                                text: root.activeQuote ? StocksService.formatPrice(root.activeQuote.price) : "--"
                                color: Theme.text
                                font: Qt.font({ family: Theme.uiFont, pixelSize: 30, weight: Font.Bold })
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.activeQuote ? (StocksService.formatPct(root.activeQuote.pct) + " 今日") : "--"
                                color: StocksService.discreet ? Theme.textMuted : root.activeColor
                                font.family: Theme.uiFont
                                font.features: ({ "tnum": 1 })
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                renderType: Text.QtRendering
                            }
                        }
                    }

                    // Alert pill
                    Rectangle {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        height: 26
                        width: alertRow.implicitWidth + 14
                        radius: 13
                        color: root.activeAlert ? root.inkBg : (alertHover.hovered ? Theme.wellInCard : "transparent")
                        border.width: root.activeAlert ? 0 : 1
                        border.color: root.ringOutline

                        Row {
                            id: alertRow
                            anchors.centerIn: parent
                            spacing: 4
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.activeAlert ? "notifications_active" : "notifications_none"
                                font.family: Theme.symbolFont
                                font.pixelSize: 14
                                color: root.activeAlert ? root.inkFg : Theme.textMuted
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.activeAlert ? ("±" + root.activeAlert.pctAbs.toFixed(1) + "%") : "提醒"
                                color: root.activeAlert ? root.inkFg : Theme.textMuted
                                font.family: Theme.uiFont
                                font.pixelSize: 11
                                font.weight: Font.Medium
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

                // Generous breathing Sparkline with soft gradient fill & terminal dot
                Canvas {
                    id: sparkCanvas
                    width: parent.width
                    height: Math.max(44, Math.min(120, Math.round(50 + (root.height - 478) * 0.25)))
                    renderStrategy: Canvas.Cooperative
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const pts = root.activeHistory;
                        const col = root.activeColor;
                        if (!pts || pts.length < 2) {
                            ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, 0.28);
                            ctx.lineWidth = 1.5;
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
                        const padX = 4;
                        const padY = 6;
                        const w = Math.max(1, width - padX * 2);
                        const h = Math.max(1, height - padY * 2);
                        const grad = ctx.createLinearGradient(0, padY, 0, height);
                        grad.addColorStop(0, Qt.rgba(col.r, col.g, col.b, 0.22));
                        grad.addColorStop(1, Qt.rgba(col.r, col.g, col.b, 0.0));

                        let lastX = padX;
                        let lastY = padY + h * 0.5;
                        ctx.beginPath();
                        for (let i = 0; i < pts.length; i++) {
                            const x = padX + (i / (pts.length - 1)) * w;
                            const y = padY + (1 - (pts[i] - lo) / span) * h;
                            if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                            lastX = x;
                            lastY = y;
                        }
                        ctx.strokeStyle = col;
                        ctx.lineWidth = 2.0;
                        ctx.lineJoin = "round";
                        ctx.lineCap = "round";
                        ctx.stroke();

                        ctx.lineTo(lastX, height);
                        ctx.lineTo(padX, height);
                        ctx.closePath();
                        ctx.fillStyle = grad;
                        ctx.fill();

                        ctx.beginPath();
                        ctx.arc(lastX, lastY, 3.0, 0, Math.PI * 2);
                        ctx.fillStyle = col;
                        ctx.fill();
                    }
                }

                // Intraday Range Bar
                Column {
                    width: parent.width
                    spacing: 4

                    Item {
                        width: parent.width
                        height: 8

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 3.5
                            radius: 1.75
                            color: Qt.rgba(root.activeColor.r, root.activeColor.g, root.activeColor.b, 0.18)
                        }
                        Rectangle {
                            width: 8
                            height: 8
                            radius: 4
                            color: root.activeColor
                            border.width: 1.5
                            border.color: Theme.glassLight ? "#FFFFFF" : "#1C1C1E"
                            x: Math.max(0, Math.min(parent.width - width, root.rangePos * (parent.width - width)))
                        }
                    }

                    Item {
                        width: parent.width
                        height: 13

                        Text {
                            anchors.left: parent.left
                            text: root.activeQuote ? ("低 " + StocksService.formatPrice(root.activeQuote.low)) : ""
                            color: Theme.textMuted
                            font.family: Theme.uiFont
                            font.features: ({ "tnum": 1 })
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
                            font.family: Theme.uiFont
                            font.features: ({ "tnum": 1 })
                            font.pixelSize: 10
                        }
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: root.hairlineCol }

            // 3. Add symbol input
            Rectangle {
                width: parent.width
                height: 34
                radius: 17
                color: Theme.wellInCard
                border.width: symInput.activeFocus ? 1.5 : 0
                border.color: Theme.accent

                Text {
                    id: addIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 12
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
                    font.family: Theme.uiFont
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
                    radius: 13
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.inkBg

                    Text {
                        anchors.centerIn: parent
                        text: "add"
                        font.family: Theme.symbolFont
                        font.pixelSize: 16
                        color: root.inkFg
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

            // 4. Clean Watchlist rows directly on canvas (separated by subtle hairlines, no heavy boxes)
            ListView {
                width: parent.width
                height: Math.max(72, Math.round(parent.height - (root.activeQuote ? (170 + sparkCanvas.height) : 59)))
                clip: true
                spacing: 2
                model: StocksService.items

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool isActive: modelData.symbol === StocksService.activeSymbol
                    readonly property color pctCol: StocksService.colorForPct(modelData.pct)

                    width: ListView.view ? ListView.view.width : 332
                    height: 44
                    radius: 12
                    color: isActive ? Theme.wellInCard : (rowHover.hovered ? Theme.wellInCard : "transparent")

                    HoverHandler { id: rowHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: StocksService.setActiveSymbol(modelData.symbol)
                    }

                    // Active left dot accent
                    Rectangle {
                        visible: isActive
                        width: 3
                        height: 18
                        radius: 1.5
                        anchors.left: parent.left
                        anchors.leftMargin: 5
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.inkBg
                    }

                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: modelData.name || modelData.symbol
                            color: Theme.text
                            font.family: Theme.uiFont
                            font.pixelSize: 13
                            font.weight: isActive ? Font.Bold : Font.DemiBold
                            renderType: Text.QtRendering
                        }

                        Text {
                            text: modelData.symbol + (isActive ? " · 胶囊显示" : "")
                            color: Theme.textMuted
                            font.family: Theme.uiFont
                            font.features: ({ "tnum": 1 })
                            font.pixelSize: 10
                        }
                    }

                    Row {
                        anchors.right: delBtn.left
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        RollingDigits {
                            anchors.verticalCenter: parent.verticalCenter
                            text: StocksService.formatPrice(modelData.price)
                            color: Theme.text
                            font: Qt.font({ family: Theme.uiFont, pixelSize: 13, weight: Font.Bold })
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 56
                            horizontalAlignment: Text.AlignRight
                            text: StocksService.formatPct(modelData.pct)
                            color: pctCol
                            font.family: Theme.uiFont
                            font.features: ({ "tnum": 1 })
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            renderType: Text.QtRendering
                        }
                    }

                    Rectangle {
                        id: delBtn
                        width: 22
                        height: 22
                        radius: 11
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        color: delHover.hovered ? Theme.dangerTint : "transparent"
                        visible: StocksService.symbols.length > 1
                        opacity: (rowHover.hovered || delHover.hovered) ? 1.0 : 0.25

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
