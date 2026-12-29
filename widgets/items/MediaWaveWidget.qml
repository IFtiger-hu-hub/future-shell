import QtQuick
import "../../tray/theme"
import "../../tray/services"
import "../../tray/components"
import "../../shared"

// M3 Expressive Compact Wavy Media Pill (3x1) with Seek, Prev/Next & Wheel Volume
Rectangle {
    id: root
    property int widgetCols: 3
    property int widgetRows: 1
    property bool previewMode: false

    radius: Math.min(28, height * 0.5)
    color: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh

    readonly property var player: SystemServices.activePlayer
    readonly property bool playing: !!(player && player.isPlaying)
    readonly property string trackTitle: (player && player.trackTitle) ? String(player.trackTitle) : "暂无播放媒体"
    readonly property string trackArtist: (player && player.trackArtist) ? String(player.trackArtist) : "滚轮可调音量 · 进度可点选"

    property real trackPosSec: 0
    property real trackLenSec: 0
    property bool showVol: false

    function normSec(v) {
        const n = Number(v) || 0;
        if (!isFinite(n) || n <= 0)
            return 0;
        return n > 360000 ? (n / 1000000.0) : n;
    }

    function syncPosition() {
        const p = root.player;
        if (!p) {
            trackPosSec = 0;
            trackLenSec = 0;
            return;
        }
        if (typeof p.positionChanged === "function")
            p.positionChanged();
        trackLenSec = ("length" in p) ? normSec(p.length) : 0;
        trackPosSec = ("position" in p) ? normSec(p.position) : 0;
    }

    onPlayerChanged: syncPosition()

    Timer {
        interval: 1000
        repeat: true
        running: !root.previewMode && root.visible && !!root.player && root.playing
        onTriggered: root.syncPosition()
    }

    Timer {
        id: volTimer
        interval: 1200
        repeat: false
        onTriggered: root.showVol = false
    }

    WheelHandler {
        enabled: !root.previewMode
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
            if (delta !== 0) {
                SystemServices.stepVolume(delta > 0 ? 0.05 : -0.05);
                root.showVol = true;
                volTimer.restart();
            }
            event.accepted = true;
        }
    }

    Row {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 9

        // Scalloped disc icon (click switches player if multiple)
        Item {
            width: 52
            height: 52
            anchors.verticalCenter: parent.verticalCenter

            M3ExpressiveShape {
                anchors.fill: parent
                shapeKind: "scallop8"
                lobeDepth: 0.08
                fillColor: ThemeState.m3primaryContainer
            }

            Md3Icon {
                anchors.centerIn: parent
                name: root.showVol ? SystemServices.volumeIcon : (root.playing ? "album" : "music_note")
                size: 24
                fill: 1.0
                color: ThemeState.m3onPrimaryContainer
            }

            MouseArea {
                anchors.fill: parent
                enabled: !root.previewMode && (SystemServices.mprisPlayers || []).length > 1
                cursorShape: Qt.PointingHandCursor
                onClicked: SystemServices.cycleActivePlayer()
            }
        }

        // Title + seekable wavy progress
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(40, parent.width - 166)
            spacing: 2

            Text {
                width: parent.width
                text: root.showVol
                    ? ("系统音量 " + (SystemServices.muted ? "静音" : (Math.round(SystemServices.volume * 100) + "%")))
                    : root.trackTitle
                elide: Text.ElideRight
                font.family: ThemeState.uiFont
                font.pixelSize: 12
                font.weight: Font.Bold
                color: ThemeState.m3onSurface
            }

            Text {
                width: parent.width
                text: root.trackArtist
                elide: Text.ElideRight
                font.family: ThemeState.uiFont
                font.pixelSize: 10
                font.weight: Font.Medium
                color: ThemeState.m3onSurfaceVariant
            }

            Item {
                width: parent.width
                height: 12

                M3WavyLine {
                    anchors.fill: parent
                    progress: root.showVol
                        ? Math.max(0.03, Math.min(1, SystemServices.volume))
                        : (root.trackLenSec > 1 ? Math.max(0.04, Math.min(1, root.trackPosSec / root.trackLenSec)) : (root.playing ? 0.62 : 0.25))
                    activeColor: ThemeState.m3primary
                    trackColor: ThemeState.m3primaryContainer
                    strokeWidth: 2.5
                    amplitude: 2.3
                    wavelength: 13
                    animated: root.playing && !root.previewMode && !root.showVol
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !root.previewMode && !!root.player && root.trackLenSec > 1
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        const ratio = Math.max(0, Math.min(1, mouse.x / Math.max(1, width)));
                        const target = ratio * root.trackLenSec;
                        try {
                            const rawLen = Number(root.player.length) || 0;
                            root.player.position = rawLen > 360000 ? Math.round(target * 1000000) : target;
                            root.trackPosSec = target;
                        } catch (e) {}
                    }
                }
            }
        }

        // Prev / Play-Pause / Next compact controls
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            Rectangle {
                width: 26
                height: 26
                radius: 13
                anchors.verticalCenter: parent.verticalCenter
                color: ThemeState.m3surfaceContainer

                Md3Icon {
                    anchors.centerIn: parent
                    name: "skip_previous"
                    size: 16
                    fill: 1.0
                    color: ThemeState.m3onSurface
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !root.previewMode && !!root.player
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.player.previous()
                }
            }

            Rectangle {
                width: 38
                height: 38
                radius: 19
                anchors.verticalCenter: parent.verticalCenter
                color: ThemeState.m3primary

                Md3Icon {
                    anchors.centerIn: parent
                    name: root.playing ? "pause" : "play_arrow"
                    size: 20
                    fill: 1.0
                    color: ThemeState.m3onPrimary
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !root.previewMode && !!root.player
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.player.togglePlaying()
                }
            }

            Rectangle {
                width: 26
                height: 26
                radius: 13
                anchors.verticalCenter: parent.verticalCenter
                color: ThemeState.m3surfaceContainer

                Md3Icon {
                    anchors.centerIn: parent
                    name: "skip_next"
                    size: 16
                    fill: 1.0
                    color: ThemeState.m3onSurface
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !root.previewMode && !!root.player
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.player.next()
                }
            }
        }
    }
}
