// widget: 媒体播放
// span: 2
// minSpan: 1
// priority: 80
// popup:
// desc: M3 波浪音乐胶囊 · MPRIS 播放控制

import QtQuick
import ".."
import "../../tray/theme"
import "../../tray/services"
import "../../shared"

Item {
    id: root

    property var dockView: null
    property bool vertical: false
    property int spanUnits: 2
    property int iconUnit: Config.iconSize
    property bool popupOpen: false

    readonly property var player: SystemServices.activePlayer
    readonly property bool playing: !!(player && player.isPlaying)
    readonly property string titleText: (player && player.trackTitle) ? String(player.trackTitle) : "暂无媒体"

    function handlePrimaryClick(mx, my) {
        if (!player)
            return;
        if (!vertical && spanUnits >= 2 && mx > width * 0.72) {
            player.next();
        } else {
            player.togglePlaying();
        }
    }

    // 1. Horizontal 2x1 / 3x1
    Row {
        visible: !root.vertical && root.spanUnits >= 2
        anchors.fill: parent
        anchors.leftMargin: Math.max(8, Math.round(root.iconUnit * 0.16))
        anchors.rightMargin: Math.max(8, Math.round(root.iconUnit * 0.16))
        spacing: Math.max(6, Math.round(root.iconUnit * 0.14))

        Item {
            width: Math.max(26, Math.round(root.iconUnit * 0.58))
            height: width
            anchors.verticalCenter: parent.verticalCenter

            M3ExpressiveShape {
                anchors.fill: parent
                shapeKind: "scallop8"
                lobeDepth: 0.08
                fillColor: root.playing ? ThemeState.m3primary : ThemeState.m3primaryContainer
            }

            Text {
                anchors.centerIn: parent
                text: root.playing ? "pause" : "play_arrow"
                font.family: Theme.symbolFont
                font.pixelSize: Math.max(15, Math.round(parent.width * 0.56))
                font.variableAxes: ({ "FILL": 1.0, "wght": 600, "GRAD": 0, "opsz": 20 })
                color: root.playing ? ThemeState.m3onPrimary : ThemeState.m3onPrimaryContainer
                renderType: Text.QtRendering
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(20, parent.width - Math.max(26, Math.round(root.iconUnit * 0.58)) - parent.spacing)
            spacing: 2

            FadeText {
                width: parent.width
                elide: Text.ElideRight
                text: root.titleText
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: Math.max(10, Math.round(root.iconUnit * 0.23))
                font.weight: Font.Bold
                renderType: Text.QtRendering
            }

            M3WavyLine {
                width: parent.width
                height: 10
                progress: root.playing ? 0.65 : 0.25
                activeColor: ThemeState.m3primary
                trackColor: ThemeState.m3primaryContainer
                strokeWidth: 2.2
                amplitude: 2.0
                wavelength: 11
                animated: root.playing && root.visible && (!root.dockView || root.dockView.revealed)
            }
        }
    }

    // 2. Compact 1x1 or Vertical
    Item {
        visible: root.vertical || root.spanUnits < 2
        anchors.fill: parent

        Item {
            anchors.centerIn: parent
            width: Math.max(28, Math.round(root.iconUnit * 0.66))
            height: width

            M3ExpressiveShape {
                anchors.fill: parent
                shapeKind: "scallop8"
                lobeDepth: 0.08
                fillColor: root.playing ? ThemeState.m3primary : ThemeState.m3primaryContainer
            }

            Text {
                anchors.centerIn: parent
                text: root.playing ? "pause" : "music_note"
                font.family: Theme.symbolFont
                font.pixelSize: Math.max(16, Math.round(parent.width * 0.52))
                font.variableAxes: ({ "FILL": 1.0, "wght": 600, "GRAD": 0, "opsz": 20 })
                color: root.playing ? ThemeState.m3onPrimary : ThemeState.m3onPrimaryContainer
                renderType: Text.QtRendering
            }
        }
    }
}
