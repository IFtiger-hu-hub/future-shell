import QtQuick

// Tabular-numeral digit rolling primitive (inspired by NodeLane Island's `numeric` transition).
// Scrolls only changed digit glyphs vertically while keeping width steady and text crisp (no blur/scale).
Row {
    id: root

    property string text: ""
    property color color: "#111827"
    property font font: Qt.font({ pixelSize: 13, weight: Font.DemiBold })
    property int duration: 240
    property bool animate: true
    property real previousNumber: NaN
    property int rollDirection: 1  // 1 = up (increasing), -1 = down (decreasing)

    spacing: 0

    readonly property var chars: {
        const s = String(root.text || "");
        const out = [];
        for (let i = 0; i < s.length; i++)
            out.push(s.charAt(i));
        return out;
    }

    onTextChanged: {
        const cleaned = String(root.text || "").replace(/[^0-9.\-+]/g, "");
        const num = parseFloat(cleaned);
        if (isFinite(num) && isFinite(root.previousNumber) && num !== root.previousNumber)
            root.rollDirection = num > root.previousNumber ? 1 : -1;
        if (isFinite(num))
            root.previousNumber = num;
    }

    Repeater {
        model: root.chars.length

        Item {
            id: cell
            required property int index
            readonly property string ch: root.chars[index] || ""
            readonly property bool isDigit: ch >= "0" && ch <= "9"

            width: measure.implicitWidth
            height: measure.implicitHeight
            clip: true

            Text {
                id: measure
                text: cell.ch
                font: root.font
                color: "transparent"
            }

            Text {
                id: glyph
                property real slideOffset: 0
                text: cell.ch
                font: root.font
                color: root.color
                y: slideOffset
                opacity: 1.0
                anchors.horizontalCenter: parent.horizontalCenter

                NumberAnimation {
                    id: rollAnim
                    target: glyph
                    property: "slideOffset"
                    from: root.rollDirection * Math.max(6, measure.implicitHeight * 0.45)
                    to: 0
                    duration: root.duration
                    easing.type: Easing.OutCubic
                }

                onTextChanged: {
                    if (root.animate && cell.isDigit && visible) {
                        rollAnim.restart();
                    } else {
                        slideOffset = 0;
                    }
                }
            }
        }
    }
}
