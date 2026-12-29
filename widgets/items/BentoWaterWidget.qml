import QtQuick
import "../../tray/theme"
import ".."

// Tactile Bento 8-Glass Hydration Tracker Card (3x2)
// "3 / 8 杯", "下一杯 11:00", high-contrast black "喝一杯" & gray "撤销" pills,
// and 8 tapered physical water glasses with rising sky-blue liquid & scheduled time labels.
BentoCard {
    id: root
    widgetCols: 3
    widgetRows: 2

    readonly property var scheduleSlots: ["07:40", "08:30", "09:45", "11:00", "12:30", "14:00", "15:30", "17:00"]
    readonly property int mlValue: root.previewMode ? 750 : DesktopWidgetManager.waterMl
    readonly property int filledCups: Math.max(0, Math.min(8, Math.round(mlValue / 250)))
    readonly property string nextTimeText: (filledCups < scheduleSlots.length)
        ? ("下一杯 " + scheduleSlots[filledCups] + " · 已饮 " + mlValue + " ml")
        : ("今日 8 杯目标已达成 · " + mlValue + " ml")

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        // 1. Top Header: Primary metric + subtitle on left; Undo + Add glass pills on right
        Item {
            width: parent.width
            height: 42

            Column {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Text {
                    text: root.filledCups + " / 8 杯"
                    font.family: ThemeState.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 22
                    font.weight: Font.Bold
                    lineHeight: 0.95
                    color: root.inkColor
                }

                Text {
                    text: root.previewMode ? "下一杯 11:00" : root.nextTimeText
                    font.family: ThemeState.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: root.filledCups >= 8 ? root.accentGreen : root.mutedColor
                }
            }

            Row {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: 2
                spacing: 5

                BentoPillButton {
                    visible: !root.previewMode && root.mlValue > 0
                    label: "撤销"
                    primary: false
                    pillHeight: 26
                    horizontalPad: 10
                    onClicked: DesktopWidgetManager.addWater(-250)
                }

                BentoPillButton {
                    label: "喝一杯"
                    primary: true
                    enabledClick: !root.previewMode
                    pillHeight: 26
                    horizontalPad: 12
                    onClicked: DesktopWidgetManager.addWater(250)
                }
            }
        }

        // 2. Row of 8 Tapered Physical Water Glasses with Timestamp Labels
        Row {
            id: glassesRow
            width: parent.width
            height: 104
            spacing: 5

            readonly property real slotWidth: (width - spacing * 7) / 8

            Repeater {
                model: 8

                delegate: Item {
                    id: cupSlot
                    required property int index

                    readonly property bool isFilled: index < root.filledCups
                    readonly property bool isNext: index === root.filledCups
                    property real fillRatio: isFilled ? 1.0 : 0.0

                    Behavior on fillRatio {
                        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
                    }

                    onFillRatioChanged: glassCanvas.requestPaint()
                    onIsNextChanged: glassCanvas.requestPaint()

                    Connections {
                        target: root
                        function onIsLightChanged() { glassCanvas.requestPaint(); }
                    }

                    width: glassesRow.slotWidth
                    height: parent.height
                    scale: cupMouse.pressed ? 0.94 : 1.0
                    Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                    Canvas {
                        id: glassCanvas
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 28
                        height: 82
                        antialiasing: true

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);

                            const topY = 5;
                            const botY = height - 5;
                            const h = botY - topY;
                            const topHalf = 11.5;
                            const botHalf = 8.0;
                            const cx = width * 0.5;
                            const br = 3.5;

                            function traceCupPath() {
                                ctx.beginPath();
                                ctx.moveTo(cx - topHalf, topY);
                                ctx.lineTo(cx + topHalf, topY);
                                ctx.lineTo(cx + botHalf, botY - br);
                                ctx.quadraticCurveTo(cx + botHalf, botY, cx + botHalf - br, botY);
                                ctx.lineTo(cx - botHalf + br, botY);
                                ctx.quadraticCurveTo(cx - botHalf, botY, cx - botHalf, botY - br);
                                ctx.closePath();
                            }

                            // 1. Empty glass interior background
                            traceCupPath();
                            ctx.fillStyle = cupSlot.isNext
                                ? (root.isLight ? "#F0F7FF" : "#1A2940")
                                : (root.isLight ? "#F4F6F9" : "#22262E");
                            ctx.fill();

                            // 2. Animated rising blue water liquid inside clipped trapezoid
                            if (cupSlot.fillRatio > 0.01) {
                                ctx.save();
                                traceCupPath();
                                ctx.clip();

                                const fillH = h * 0.84 * cupSlot.fillRatio;
                                const waterTop = botY - fillH;
                                const grad = ctx.createLinearGradient(0, waterTop, 0, botY);
                                grad.addColorStop(0, "#59ACFF");
                                grad.addColorStop(1, "#2F88FF");

                                ctx.fillStyle = grad;
                                ctx.fillRect(0, waterTop, width, fillH + 2);

                                // Crisp top liquid meniscus highlight
                                ctx.fillStyle = "#88C5FF";
                                ctx.fillRect(0, waterTop, width, 2.2);
                                ctx.restore();
                            }

                            // 3. Tapered glass rim & wall stroke
                            traceCupPath();
                            ctx.lineWidth = cupSlot.isNext ? 1.7 : 1.15;
                            if (cupSlot.isNext)
                                ctx.strokeStyle = "#2F88FF";
                            else if (cupSlot.fillRatio > 0.5)
                                ctx.strokeStyle = "#2F88FF";
                            else
                                ctx.strokeStyle = root.isLight ? "#D7DDE6" : "#343A46";
                            ctx.stroke();

                            // 4. Centered "+" prompt on the next scheduled glass
                            if (cupSlot.isNext) {
                                const midY = (topY + botY) * 0.5;
                                ctx.strokeStyle = "#2F88FF";
                                ctx.lineWidth = 1.8;
                                ctx.lineCap = "round";
                                ctx.beginPath();
                                ctx.moveTo(cx - 3.8, midY);
                                ctx.lineTo(cx + 3.8, midY);
                                ctx.moveTo(cx, midY - 3.8);
                                ctx.lineTo(cx, midY + 3.8);
                                ctx.stroke();
                            }
                        }
                    }

                    // Scheduled cup time label underneath
                    Text {
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.scheduleSlots[cupSlot.index] || ""
                        font.family: ThemeState.uiFont
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: 9
                        font.weight: cupSlot.isNext ? Font.Bold : Font.Medium
                        color: cupSlot.isNext
                            ? root.accentBlue
                            : (cupSlot.isFilled ? root.inkColor : root.faintColor)
                    }

                    MouseArea {
                        id: cupMouse
                        anchors.fill: parent
                        enabled: !root.previewMode
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (cupSlot.index === root.filledCups)
                                DesktopWidgetManager.addWater(250);
                            else if (cupSlot.index === root.filledCups - 1)
                                DesktopWidgetManager.addWater(-250);
                            else
                                DesktopWidgetManager.setWaterGlasses(cupSlot.index + 1);
                        }
                    }
                }
            }
        }
    }
}
