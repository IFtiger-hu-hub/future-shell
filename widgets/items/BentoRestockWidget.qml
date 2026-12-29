import QtQuick
import "../../tray/theme"
import "../../tray/components"
import ".."

// Tactile Bento "Running low" 2x2 Illustrated Restock Checklist Grid (2x2)
// Four soft-gray rounded bays with custom tactile product illustrations (paper roll,
// coral coffee pouch, blue detergent bottle, mint toothpaste tube) and + / green ✓ badges.
BentoCard {
    id: root
    widgetCols: 2
    widgetRows: 2

    readonly property var items: root.previewMode
        ? [
            { key: "paper",  label: "抽纸",   kind: "paper",  checked: false },
            { key: "coffee", label: "咖啡豆", kind: "coffee", checked: true },
            { key: "wash",   label: "洗衣液", kind: "wash",   checked: false },
            { key: "paste",  label: "牙膏",   kind: "paste",  checked: true }
        ]
        : (DesktopWidgetManager.bentoRestockItems || [])

    readonly property int remainingCount: {
        const list = root.items;
        let c = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && !list[i].checked)
                c++;
        }
        return c;
    }

    Column {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        // Header: "待补货" + remaining badge / quick reset
        Item {
            width: parent.width
            height: 20

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "待补货"
                font.family: ThemeState.uiFont
                font.pixelSize: 14
                font.weight: Font.Bold
                color: root.inkColor
            }

            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 19
                width: statusTxt.implicitWidth + 12
                radius: 9.5
                color: root.remainingCount === 0 ? root.accentGreenSoft : root.subtleBg

                Text {
                    id: statusTxt
                    anchors.centerIn: parent
                    text: root.remainingCount === 0 ? "已备齐 · 重置" : ("缺 " + root.remainingCount + " 项")
                    font.family: ThemeState.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: root.remainingCount === 0 ? root.accentGreen : root.mutedColor
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !root.previewMode && root.remainingCount === 0
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: DesktopWidgetManager.resetBentoRestock()
                }
            }
        }

        // 2x2 Tactile Product Grid
        Grid {
            width: parent.width
            height: parent.height - 28
            columns: 2
            spacing: 8

            Repeater {
                model: root.items

                delegate: Rectangle {
                    id: tile
                    required property var modelData
                    required property int index

                    readonly property bool isChecked: !!modelData.checked
                    readonly property string kind: String(modelData.kind || "paper")

                    width: Math.floor((parent.width - 8) / 2)
                    height: Math.floor((parent.height - 8) / 2)
                    radius: 14
                    color: tileArea.containsMouse ? root.subtleHoverBg : root.subtleBg
                    scale: tileArea.pressed ? 0.96 : 1.0

                    Behavior on color { ColorAnimation { duration: 130 } }
                    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                    // Custom miniature tactile product illustration
                    Canvas {
                        id: iconCanvas
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -4
                        anchors.horizontalCenterOffset: -4
                        width: 38
                        height: 38
                        antialiasing: true

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const k = tile.kind;

                            if (k === "paper") {
                                // White paper roll cylinder + gray inner tube core
                                ctx.fillStyle = "#FFFFFF";
                                ctx.strokeStyle = "#CBD5E1";
                                ctx.lineWidth = 1.2;
                                ctx.beginPath();
                                ctx.roundedRect(7, 10, 22, 21, 5, 5);
                                ctx.fill();
                                ctx.stroke();

                                // Loose sheet flap
                                ctx.fillStyle = "#F8FAFC";
                                ctx.beginPath();
                                ctx.roundedRect(24, 17, 7, 13, 2, 2);
                                ctx.fill();
                                ctx.stroke();

                                // Top oval & hollow cardboard core
                                ctx.fillStyle = "#F1F5F9";
                                ctx.beginPath();
                                ctx.ellipse(7, 7, 22, 8);
                                ctx.fill();
                                ctx.stroke();

                                ctx.fillStyle = "#94A3B8";
                                ctx.beginPath();
                                ctx.ellipse(14, 9.5, 8, 3);
                                ctx.fill();
                            } else if (k === "coffee") {
                                // Coral-red coffee/snack pouch with top seal & cream label
                                ctx.fillStyle = "#EF4444";
                                ctx.beginPath();
                                ctx.roundedRect(9, 7, 20, 25, 4, 4);
                                ctx.fill();

                                ctx.fillStyle = "#DC2626";
                                ctx.fillRect(9, 7, 20, 4);

                                ctx.fillStyle = "#FEF3C7";
                                ctx.beginPath();
                                ctx.roundedRect(12, 15, 14, 10, 2.5, 2.5);
                                ctx.fill();

                                ctx.fillStyle = "#78350F";
                                ctx.beginPath();
                                ctx.arc(19, 20, 2.6, 0, Math.PI * 2);
                                ctx.fill();
                            } else if (k === "wash") {
                                // Sky-blue detergent bottle + white cap + handle hole
                                ctx.fillStyle = "#2F88FF";
                                ctx.beginPath();
                                ctx.roundedRect(9, 11, 20, 22, 6, 6);
                                ctx.fill();

                                // White cap
                                ctx.fillStyle = "#E2E8F0";
                                ctx.beginPath();
                                ctx.roundedRect(14, 6, 9, 6, 2, 2);
                                ctx.fill();

                                // Handle cutout & label droplet
                                ctx.save();
                                ctx.globalCompositeOperation = "destination-out";
                                ctx.fillStyle = "#000000";
                                ctx.beginPath();
                                ctx.roundedRect(22, 15, 4, 8, 2, 2);
                                ctx.fill();
                                ctx.restore();

                                ctx.fillStyle = "rgba(255,255,255,0.85)";
                                ctx.beginPath();
                                ctx.arc(16, 23, 3.5, 0, Math.PI * 2);
                                ctx.fill();
                            } else {
                                // Mint-green squeeze tube + white cap
                                ctx.fillStyle = "#10B981";
                                ctx.beginPath();
                                ctx.moveTo(11, 8);
                                ctx.lineTo(27, 8);
                                ctx.lineTo(24, 27);
                                ctx.lineTo(14, 27);
                                ctx.closePath();
                                ctx.fill();

                                // Top crimp highlight
                                ctx.fillStyle = "#059669";
                                ctx.fillRect(11, 7, 16, 3);

                                // White label stripe & bottom cap
                                ctx.fillStyle = "rgba(255,255,255,0.85)";
                                ctx.fillRect(14, 15, 10, 5);

                                ctx.fillStyle = "#E2E8F0";
                                ctx.beginPath();
                                ctx.roundedRect(15.5, 27, 7, 5, 1.5, 1.5);
                                ctx.fill();
                            }
                        }
                    }

                    // Micro product label bottom-left
                    Text {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 8
                        anchors.bottomMargin: 5
                        width: parent.width - 34
                        elide: Text.ElideRight
                        text: String(tile.modelData.label || "")
                        font.family: ThemeState.uiFont
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        color: tile.isChecked ? root.faintColor : root.mutedColor
                    }

                    // Bottom-right circular + / green ✓ badge
                    Rectangle {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 5
                        width: 20
                        height: 20
                        radius: 10
                        color: tile.isChecked ? root.accentGreen : root.surfaceColor
                        border.width: tile.isChecked ? 0 : 1
                        border.color: tileArea.containsMouse ? root.accentBlue : root.borderColor

                        Behavior on color { ColorAnimation { duration: 140 } }

                        Md3Icon {
                            anchors.centerIn: parent
                            name: tile.isChecked ? "check" : "add"
                            size: 13
                            weight: 700
                            color: tile.isChecked ? "#FFFFFF" : (tileArea.containsMouse ? root.accentBlue : root.inkColor)
                        }
                    }

                    MouseArea {
                        id: tileArea
                        anchors.fill: parent
                        enabled: !root.previewMode
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: DesktopWidgetManager.toggleBentoRestock(tile.index)
                    }
                }
            }
        }
    }
}
