import QtQuick
import "../../tray/theme"
import "../../tray/components"
import ".."

// Tactile Bento Daily Budget & Serrated Paper Receipt Card (3x2)
// Left column: remaining budget hero, emerald progress bar, preset/inline expense entry & Undo.
// Right column: physical white thermal paper receipt with zigzag tear-off bottom edge & itemized total.
BentoCard {
    id: root
    widgetCols: 3
    widgetRows: 2

    property bool addingCustom: false
    property int quickPresetIdx: 0
    property real receiptSlideY: 0

    readonly property var quickPresets: [
        { label: "午餐简餐", amount: 24.0 },
        { label: "美式咖啡", amount: 15.0 },
        { label: "地铁公交", amount: 4.0 },
        { label: "下午茶饮", amount: 18.0 }
    ]

    Component.onDestruction: {
        if (root.addingCustom || nameInput.activeFocus || amtInput.activeFocus)
            DesktopWidgetManager.setKeyboardFocus(false);
    }

    Connections {
        target: DesktopWidgetManager
        function onWantKeyboardFocusChanged() {
            if (!DesktopWidgetManager.wantKeyboardFocus && root.addingCustom) {
                root.addingCustom = false;
                nameInput.focus = false;
                amtInput.focus = false;
            }
        }
    }

    readonly property int dailyLimit: root.previewMode ? 100 : DesktopWidgetManager.bentoBudgetLimit
    readonly property var expenseList: root.previewMode
        ? [
            { label: "地铁通勤", amount: 4.0 },
            { label: "拿铁咖啡", amount: 16.5 },
            { label: "生鲜果蔬", amount: 28.5 }
        ]
        : (DesktopWidgetManager.bentoExpenses || [])

    readonly property real totalSpent: {
        const list = root.expenseList;
        let sum = 0;
        for (let i = 0; i < list.length; i++)
            sum += Number(list[i] ? list[i].amount : 0) || 0;
        return Math.round(sum * 100) / 100;
    }

    readonly property real remainAmount: Math.round((dailyLimit - totalSpent) * 100) / 100
    readonly property real remainRatio: Math.max(0.0, Math.min(1.0, remainAmount / Math.max(1, dailyLimit)))
    readonly property var visibleReceiptRows: expenseList.slice(-3)

    function fmtMoney(val) {
        const n = Math.abs(Number(val) || 0);
        if (Math.abs(n - Math.round(n)) < 0.005)
            return String(Math.round(n));
        return n.toFixed(2);
    }

    function fmtReceiptMoney(val) {
        return "¥" + (Number(val) || 0).toFixed(2);
    }

    function triggerReceiptFeed() {
        feedAnim.restart();
    }

    function logQuickExpense() {
        const p = root.quickPresets[root.quickPresetIdx % root.quickPresets.length];
        root.quickPresetIdx = (root.quickPresetIdx + 1) % root.quickPresets.length;
        DesktopWidgetManager.addBentoExpense(p.label, p.amount);
        root.triggerReceiptFeed();
    }

    function openCustomInput() {
        if (root.previewMode)
            return;
        nameInput.text = "";
        amtInput.text = "";
        root.addingCustom = true;
        DesktopWidgetManager.setKeyboardFocus(true);
        Qt.callLater(() => nameInput.forceActiveFocus());
    }

    function submitCustomInput() {
        const lbl = nameInput.text.trim() || "日常消费";
        const amt = parseFloat(amtInput.text);
        if (isFinite(amt) && amt > 0) {
            DesktopWidgetManager.addBentoExpense(lbl, amt);
            root.triggerReceiptFeed();
        }
        root.addingCustom = false;
        nameInput.focus = false;
        amtInput.focus = false;
        DesktopWidgetManager.setKeyboardFocus(false);
    }

    onIsLightChanged: receiptCanvas.requestPaint()

    NumberAnimation {
        id: feedAnim
        target: root
        property: "receiptSlideY"
        from: -7
        to: 0
        duration: 200
        easing.type: Easing.OutCubic
    }

    Row {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        // 1. Left Column: Budget Remaining + Emerald Progress Bar + CTA Controls
        Item {
            width: 126
            height: parent.height

            Column {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: 4

                // Big remaining balance
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: (root.remainAmount < 0 ? "-¥" : "¥") + root.fmtMoney(root.remainAmount)
                    font.family: ThemeState.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 27
                    font.weight: Font.Bold
                    lineHeight: 0.94
                    color: root.remainAmount < 0 ? root.accentRed : root.inkColor
                }

                // Clickable daily limit subtitle
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: "今日 ¥" + root.dailyLimit + " 预算剩余"
                    font.family: ThemeState.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: root.mutedColor

                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.previewMode
                        cursorShape: Qt.PointingHandCursor
                        onClicked: DesktopWidgetManager.cycleBentoBudgetLimit()
                    }
                }

                Item { width: 1; height: 4 }

                // Emerald Green horizontal progress bar
                Rectangle {
                    width: parent.width
                    height: 8
                    radius: 4
                    color: root.subtleBg

                    Rectangle {
                        height: parent.height
                        width: Math.round(parent.width * root.remainRatio)
                        radius: 4
                        color: root.remainAmount < 0
                            ? root.accentRed
                            : (root.remainRatio < 0.22 ? root.accentOrange : root.accentGreen)

                        Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }
                }
            }

            // Bottom Action Controls (Default Pills vs Inline Custom Entry)
            Row {
                visible: !root.addingCustom
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                spacing: 5

                BentoPillButton {
                    label: "记一笔"
                    primary: true
                    enabledClick: !root.previewMode
                    pillHeight: 27
                    horizontalPad: 11
                    onClicked: root.openCustomInput()
                }

                // Quick one-tap preset add (+¥) or Undo pill
                BentoPillButton {
                    visible: !root.previewMode && root.expenseList.length > 0
                    label: "撤销"
                    primary: false
                    pillHeight: 27
                    horizontalPad: 9
                    onClicked: DesktopWidgetManager.undoBentoExpense()
                }

                Rectangle {
                    visible: !root.previewMode && root.expenseList.length === 0
                    width: 27
                    height: 27
                    radius: 13.5
                    color: root.subtleBg

                    Md3Icon {
                        anchors.centerIn: parent
                        name: "bolt"
                        size: 14
                        color: root.inkColor
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.logQuickExpense()
                    }
                }
            }

            // Compact inline custom expense input (Name + ¥Amount + Enter)
            Column {
                visible: root.addingCustom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                spacing: 4

                Row {
                    width: parent.width
                    spacing: 4

                    Rectangle {
                        width: 68
                        height: 23
                        radius: 7
                        color: root.subtleBg

                        TextInput {
                            id: nameInput
                            anchors.fill: parent
                            anchors.margins: 4
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: ThemeState.uiFont
                            font.pixelSize: 10
                            color: root.inkColor
                            clip: true

                            Text {
                                visible: nameInput.text === ""
                                anchors.verticalCenter: parent.verticalCenter
                                text: "项目"
                                font.family: ThemeState.uiFont
                                font.pixelSize: 10
                                color: root.faintColor
                            }
                            Keys.onTabPressed: amtInput.forceActiveFocus()
                            Keys.onReturnPressed: amtInput.forceActiveFocus()
                            Keys.onEscapePressed: {
                                root.addingCustom = false;
                                DesktopWidgetManager.setKeyboardFocus(false);
                            }
                        }
                    }

                    Rectangle {
                        width: 54
                        height: 23
                        radius: 7
                        color: root.subtleBg

                        TextInput {
                            id: amtInput
                            anchors.fill: parent
                            anchors.margins: 4
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: ThemeState.uiFont
                            font.features: ({ "tnum": 1 })
                            font.pixelSize: 10
                            color: root.inkColor
                            clip: true

                            Text {
                                visible: amtInput.text === ""
                                anchors.verticalCenter: parent.verticalCenter
                                text: "¥金额"
                                font.family: ThemeState.uiFont
                                font.pixelSize: 10
                                color: root.faintColor
                            }
                            Keys.onReturnPressed: root.submitCustomInput()
                            Keys.onEnterPressed: root.submitCustomInput()
                            Keys.onEscapePressed: {
                                root.addingCustom = false;
                                DesktopWidgetManager.setKeyboardFocus(false);
                            }
                        }
                    }
                }

                Row {
                    spacing: 4
                    BentoPillButton {
                        label: "入账"
                        primary: true
                        pillHeight: 22
                        horizontalPad: 10
                        fontSize: 10
                        onClicked: root.submitCustomInput()
                    }
                    BentoPillButton {
                        label: "快记"
                        primary: false
                        pillHeight: 22
                        horizontalPad: 8
                        fontSize: 10
                        onClicked: {
                            root.addingCustom = false;
                            DesktopWidgetManager.setKeyboardFocus(false);
                            root.logQuickExpense();
                        }
                    }
                    BentoPillButton {
                        label: "取消"
                        primary: false
                        pillHeight: 22
                        horizontalPad: 8
                        fontSize: 10
                        onClicked: {
                            root.addingCustom = false;
                            DesktopWidgetManager.setKeyboardFocus(false);
                        }
                    }
                }
            }
        }

        // 2. Right Column: Physical White Thermal Paper Receipt with Serrated Zigzag Bottom Edge
        Item {
            width: 126
            height: parent.height

            Item {
                width: parent.width
                height: parent.height
                y: root.receiptSlideY

                Canvas {
                    id: receiptCanvas
                    anchors.fill: parent
                    antialiasing: true

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);

                        const x0 = 2;
                        const y0 = 1;
                        const rw = width - 4;
                        const rh = height - 4;
                        const topR = 7;
                        const teeth = 11;
                        const toothW = rw / teeth;
                        const toothH = 5.5;

                        function traceReceipt() {
                            ctx.beginPath();
                            ctx.moveTo(x0 + topR, y0);
                            ctx.lineTo(x0 + rw - topR, y0);
                            ctx.quadraticCurveTo(x0 + rw, y0, x0 + rw, y0 + topR);
                            ctx.lineTo(x0 + rw, y0 + rh - toothH);
                            for (let i = teeth - 1; i >= 0; i--) {
                                const txMid = x0 + (i + 0.5) * toothW;
                                const txLeft = x0 + i * toothW;
                                ctx.lineTo(txMid, y0 + rh);
                                ctx.lineTo(txLeft, y0 + rh - toothH);
                            }
                            ctx.lineTo(x0, y0 + topR);
                            ctx.quadraticCurveTo(x0, y0, x0 + topR, y0);
                            ctx.closePath();
                        }

                        // Soft paper shadow
                        ctx.save();
                        ctx.translate(0, 2);
                        traceReceipt();
                        ctx.fillStyle = root.isLight ? "rgba(15, 23, 42, 0.07)" : "rgba(0, 0, 0, 0.35)";
                        ctx.fill();
                        ctx.restore();

                        // Receipt body fill & hairline border
                        traceReceipt();
                        ctx.fillStyle = root.isLight ? "#FAFBFD" : "#21252D";
                        ctx.fill();
                        ctx.lineWidth = 1;
                        ctx.strokeStyle = root.isLight ? "#E2E6EC" : "#323743";
                        ctx.stroke();

                        // Dashed separator lines (header & total)
                        ctx.strokeStyle = root.isLight ? "#D6DCE5" : "#393F4D";
                        ctx.lineWidth = 1;
                        ctx.setLineDash([2.5, 2.5]);
                        ctx.beginPath();
                        ctx.moveTo(x0 + 9, y0 + 24);
                        ctx.lineTo(x0 + rw - 9, y0 + 24);
                        ctx.moveTo(x0 + 9, y0 + rh - 33);
                        ctx.lineTo(x0 + rw - 9, y0 + rh - 33);
                        ctx.stroke();
                        ctx.setLineDash([]);
                    }
                }

                // Receipt header
                Text {
                    x: 11
                    y: 8
                    text: "RECEIPT · 今日小票"
                    font.family: ThemeState.uiFont
                    font.pixelSize: 9
                    font.weight: Font.Bold
                    font.letterSpacing: 0.4
                    color: root.faintColor
                }

                // Line items list
                Column {
                    x: 11
                    y: 31
                    width: parent.width - 22
                    spacing: 6

                    Text {
                        visible: root.visibleReceiptRows.length === 0
                        width: parent.width
                        text: "暂无消费记录"
                        font.family: ThemeState.uiFont
                        font.pixelSize: 10
                        color: root.faintColor
                    }

                    Repeater {
                        model: root.visibleReceiptRows
                        delegate: Item {
                            required property var modelData
                            width: parent.width
                            height: 15

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 46
                                elide: Text.ElideRight
                                text: String(modelData.label || "")
                                font.family: ThemeState.uiFont
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                color: root.mutedColor
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.fmtReceiptMoney(modelData.amount)
                                font.family: ThemeState.uiFont
                                font.features: ({ "tnum": 1 })
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                color: root.inkColor
                            }
                        }
                    }
                }

                // Receipt Total footer above serrated teeth
                Item {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 11
                    anchors.rightMargin: 11
                    anchors.bottomMargin: 14
                    height: 16

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "合计"
                        font.family: ThemeState.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: root.inkColor
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.fmtReceiptMoney(root.totalSpent)
                        font.family: ThemeState.uiFont
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: root.inkColor
                    }
                }
            }
        }
    }
}
