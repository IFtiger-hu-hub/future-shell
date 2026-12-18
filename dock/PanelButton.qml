import QtQuick

// Text button with an optional leading glyph.
// variant: "normal" | "primary" | "danger" | "dangerSolid" | "ghost"
Rectangle {
    id: btn

    property string text: ""
    property string icon: ""
    property string variant: "normal"
    property bool compact: false
    readonly property bool hot: hover.hovered && enabled
    signal clicked

    readonly property color fg: {
        if (variant === "primary" || variant === "dangerSolid")
            return "white";
        if (variant === "danger")
            return Theme.danger;
        return Theme.text;
    }

    implicitWidth: row.implicitWidth + (compact ? 20 : 26)
    width: implicitWidth
    height: compact ? 28 : 32
    radius: compact ? 8 : 10
    opacity: enabled ? 1 : 0.45
    color: {
        switch (variant) {
        case "primary":
            return hot ? Qt.lighter(Theme.accent, 1.1) : Theme.accent;
        case "dangerSolid":
            return hot ? Qt.lighter(Theme.danger, 1.08) : Theme.danger;
        case "danger":
            return hot ? Theme.dangerTint : Theme.pillBg;
        case "ghost":
            return hot ? Theme.pillHover : "transparent";
        default:
            return hot ? Theme.pillHover : Theme.pillBg;
        }
    }
    border.width: (variant === "primary" || variant === "dangerSolid" || (variant === "ghost" && !hot)) ? 0 : 1
    border.color: variant === "danger" ? (hot ? Theme.dangerBorder : Theme.pillBorder) : (hot ? Theme.cardHoverBorder : Theme.pillBorder)
    scale: tap.pressed ? 0.96 : 1
    Behavior on color { ColorAnimation { duration: 130 } }
    Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6

        Glyph {
            visible: btn.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: btn.icon
            size: btn.compact ? 13 : 14
            weight: 1.8
            color: btn.fg
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: btn.text
            color: btn.fg
            font.family: Theme.uiFont
            font.pixelSize: btn.compact ? 12 : 13
            font.weight: Font.Medium
            font.hintingPreference: Font.PreferNoHinting
            renderType: Text.QtRendering
        }
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        id: tap
        onTapped: btn.clicked()
    }
}
