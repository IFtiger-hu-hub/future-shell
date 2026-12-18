import QtQuick

// Square glyph button used in panel headers, rows and toolbars.
Rectangle {
    id: b

    property string icon: ""
    property real iconSize: 15
    property bool active: false
    property bool danger: false
    readonly property bool hot: hover.hovered && enabled
    signal clicked

    width: 30
    height: 30
    radius: 9
    opacity: enabled ? 1 : 0.4
    color: {
        if (active)
            return Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.14 : 0.22);
        if (hot)
            return danger ? Theme.dangerTint : Theme.pillHover;
        return "transparent";
    }
    border.width: (hot || active) ? 1 : 0
    border.color: active
        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.38)
        : (danger ? Theme.dangerBorder : Theme.pillBorder)
    scale: tap.pressed ? 0.92 : 1
    Behavior on color { ColorAnimation { duration: 120 } }
    Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

    Glyph {
        anchors.centerIn: parent
        name: b.icon
        size: b.iconSize
        color: b.active ? Theme.accent : ((b.danger && b.hot) ? Theme.danger : (b.hot ? Theme.text : Theme.textMuted))
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        id: tap
        onTapped: b.clicked()
    }
}
