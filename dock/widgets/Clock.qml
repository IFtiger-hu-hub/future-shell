// widget: 时钟

import QtQuick
import Quickshell
import ".."

Item {
    id: root

    implicitWidth: Math.max(64, time.implicitWidth + 20)
    implicitHeight: Config.iconSize

    property var now: new Date()

    Timer {
        id: minuteTick
        interval: Math.max(250, 60000 - (root.now.getSeconds() * 1000 + root.now.getMilliseconds()) + 50)
        running: true
        repeat: false
        onTriggered: {
            root.now = new Date();
            restart();
        }
    }

    readonly property bool monoAvailable: Qt.fontFamilies().indexOf("JetBrainsMonoNL NFM") >= 0

    Text {
        id: time
        anchors.centerIn: parent
        text: Qt.formatTime(root.now, "HH:mm")
        color: Theme.text
        font.family: root.monoAvailable ? "JetBrainsMonoNL NFM" : Theme.uiFont
        font.features: ({ "tnum": 1 })
        font.pixelSize: Math.max(13, Math.round(Config.iconSize * 0.3))
        font.weight: Font.Medium
        font.hintingPreference: Font.PreferNoHinting
        renderType: Text.QtRendering
    }
}
