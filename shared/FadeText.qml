import QtQuick

// Crisp single-layer text fade transition primitive (72% -> 100% opacity, no blur or double-ghosting).
Text {
    id: root

    property int fadeDuration: 220
    property real fadeFloor: 0.72
    property bool animateFade: true
    property string _lastText: ""

    onTextChanged: () => {
        if (!animateFade || _lastText === "" || _lastText === root.text) {
            _lastText = root.text;
            return;
        }
        _lastText = root.text;
        fadeAnim.restart();
    }

    NumberAnimation {
        id: fadeAnim
        target: root
        property: "opacity"
        from: root.fadeFloor
        to: 1.0
        duration: root.fadeDuration
        easing.type: Easing.OutCubic
    }
}
