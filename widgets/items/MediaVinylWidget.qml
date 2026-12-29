import QtQuick
import QtQuick.Effects
import "../../tray/theme"
import "../../tray/services"
import "../../tray/components"
import "../../shared"

// M3 Expressive Scalloped Vinyl Media Player (2x3)
// Features: Real MPRIS position/length sync, drag-to-seek wavy bar, wheel volume control, multi-player switching.
Rectangle {
    id: root
    property int widgetCols: 2
    property int widgetRows: 3
    property bool previewMode: false

    radius: 28
    color: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh

    readonly property var player: SystemServices.activePlayer
    readonly property bool playing: !!(player && player.isPlaying)
    readonly property string trackTitle: (player && player.trackTitle) ? String(player.trackTitle) : "未在播放"
    readonly property string trackArtist: (player && player.trackArtist) ? String(player.trackArtist) : "滚轮可调音量 · 进度可拖拽"
    readonly property string artUrl: (player && player.trackArtUrl) ? String(player.trackArtUrl) : ""

    property real trackPosSec: 0
    property real trackLenSec: 0
    property bool seeking: false
    property real seekRatio: 0
    property bool showVolBanner: false

    function normSec(v) {
        const n = Number(v) || 0;
        if (!isFinite(n) || n <= 0)
            return 0;
        return n > 360000 ? (n / 1000000.0) : n;
    }

    function fmtSec(s) {
        const sec = Math.max(0, Math.floor(Number(s) || 0));
        const m = Math.floor(sec / 60);
        const r = sec % 60;
        return (m < 10 ? "0" + m : String(m)) + ":" + (r < 10 ? "0" + r : String(r));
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
        if (!seeking)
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
        id: volBannerTimer
        interval: 1300
        repeat: false
        onTriggered: root.showVolBanner = false
    }

    readonly property real liveProgress: {
        if (seeking)
            return seekRatio;
        if (trackLenSec > 1)
            return Math.max(0, Math.min(1, trackPosSec / trackLenSec));
        return playing ? 0.55 : 0.0;
    }

    WheelHandler {
        enabled: !root.previewMode
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
            if (delta !== 0) {
                SystemServices.stepVolume(delta > 0 ? 0.05 : -0.05);
                root.showVolBanner = true;
                volBannerTimer.restart();
            }
            event.accepted = true;
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 13
        spacing: 7

        // Scalloped vinyl disc centerpiece
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width - 14, 102)
            height: width

            M3ExpressiveShape {
                anchors.fill: parent
                shapeKind: "scallop10"
                lobeDepth: 0.065
                fillColor: ThemeState.m3primaryContainer
            }

            Rectangle {
                id: disc
                anchors.centerIn: parent
                width: parent.width * 0.72
                height: width
                radius: width * 0.5
                color: ThemeState.m3onSurface

                Rectangle {
                    id: discMask
                    anchors.fill: parent
                    radius: width * 0.5
                    color: "#FFFFFF"
                    visible: false
                    layer.enabled: root.artUrl !== ""
                    layer.smooth: true
                }

                Image {
                    id: albumImg
                    visible: false
                    anchors.fill: parent
                    source: root.artUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    mipmap: false
                    smooth: true
                    sourceSize: Qt.size(160, 160)
                }

                MultiEffect {
                    anchors.fill: albumImg
                    visible: root.artUrl !== "" && albumImg.status === Image.Ready
                    source: albumImg
                    maskEnabled: true
                    maskSource: discMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }

                Rectangle {
                    visible: root.artUrl === ""
                    anchors.centerIn: parent
                    width: parent.width * 0.42
                    height: width
                    radius: width * 0.5
                    color: ThemeState.m3primary

                    Rectangle {
                        anchors.centerIn: parent
                        width: 8
                        height: 8
                        radius: 4
                        color: ThemeState.m3surfaceLowest
                    }
                }

                RotationAnimator {
                    target: disc
                    from: 0
                    to: 360
                    duration: 14000
                    loops: Animation.Infinite
                    running: root.playing && !root.previewMode && root.visible
                }
            }
        }

        // Title & artist
        Column {
            width: parent.width
            spacing: 1

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.trackTitle
                elide: Text.ElideRight
                font.family: ThemeState.uiFont
                font.pixelSize: 13
                font.weight: Font.Bold
                color: ThemeState.m3onSurface
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.trackArtist
                elide: Text.ElideRight
                font.family: ThemeState.uiFont
                font.pixelSize: 10
                font.weight: Font.Medium
                color: ThemeState.m3onSurfaceVariant
            }
        }

        // Seekable Wavy Progress + Timestamps
        Column {
            width: parent.width
            spacing: 1

            Item {
                width: parent.width
                height: 16

                M3WavyLine {
                    anchors.fill: parent
                    progress: Math.max(0.03, root.liveProgress)
                    activeColor: ThemeState.m3primary
                    trackColor: ThemeState.m3primaryContainer
                    strokeWidth: 2.8
                    amplitude: 2.6
                    wavelength: 14
                    animated: root.playing && !root.previewMode && !root.seeking
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !root.previewMode && !!root.player && root.trackLenSec > 1
                    cursorShape: Qt.PointingHandCursor
                    onPressed: mouse => {
                        root.seeking = true;
                        root.seekRatio = Math.max(0, Math.min(1, mouse.x / Math.max(1, width)));
                    }
                    onPositionChanged: mouse => {
                        if (root.seeking)
                            root.seekRatio = Math.max(0, Math.min(1, mouse.x / Math.max(1, width)));
                    }
                    onReleased: {
                        if (root.seeking && root.player && root.trackLenSec > 1) {
                            const target = root.seekRatio * root.trackLenSec;
                            try {
                                const rawLen = Number(root.player.length) || 0;
                                root.player.position = rawLen > 360000 ? Math.round(target * 1000000) : target;
                                root.trackPosSec = target;
                            } catch (e) {}
                        }
                        root.seeking = false;
                    }
                    onCanceled: root.seeking = false
                }
            }

            Item {
                visible: root.trackLenSec > 1
                width: parent.width
                height: 12

                Text {
                    anchors.left: parent.left
                    text: root.fmtSec(root.seeking ? (root.seekRatio * root.trackLenSec) : root.trackPosSec)
                    font.family: ThemeState.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 9
                    color: ThemeState.m3onSurfaceVariant
                }
                Text {
                    anchors.right: parent.right
                    text: root.fmtSec(root.trackLenSec)
                    font.family: ThemeState.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 9
                    color: ThemeState.m3onSurfaceVariant
                }
            }
        }

        // Pill playback controls card
        Rectangle {
            width: parent.width
            height: 42
            radius: 21
            color: ThemeState.m3surfaceContainer

            Row {
                anchors.centerIn: parent
                spacing: 12

                Item {
                    width: 28; height: 28
                    anchors.verticalCenter: parent.verticalCenter
                    Md3Icon {
                        anchors.centerIn: parent
                        name: "skip_previous"
                        size: 20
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
                    width: 46
                    height: 30
                    radius: 15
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

                Item {
                    width: 28; height: 28
                    anchors.verticalCenter: parent.verticalCenter
                    Md3Icon {
                        anchors.centerIn: parent
                        name: "skip_next"
                        size: 20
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

        // Footer: Volume Banner OR Multi-Player Source Switcher
        Rectangle {
            width: parent.width
            height: Math.max(26, root.height - (root.trackLenSec > 1 ? 260 : 247))
            radius: 14
            color: root.showVolBanner ? ThemeState.m3tertiaryContainer : ThemeState.m3secondaryContainer

            Row {
                anchors.centerIn: parent
                spacing: 5

                Md3Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.showVolBanner
                        ? SystemServices.volumeIcon
                        : (root.playing ? "graphic_eq" : "music_note")
                    size: 14
                    color: root.showVolBanner ? ThemeState.m3onTertiaryContainer : ThemeState.m3onSecondaryContainer
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        if (root.showVolBanner)
                            return SystemServices.muted ? "已静音" : ("音量 " + Math.round(SystemServices.volume * 100) + "%");
                        const cnt = (SystemServices.mprisPlayers || []).length;
                        const base = root.player ? (root.player.identity || "MPRIS") : "待机中";
                        return cnt > 1 ? (base + " · 点切源(" + cnt + ")") : base;
                    }
                    font.family: ThemeState.uiFont
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: root.showVolBanner ? ThemeState.m3onTertiaryContainer : ThemeState.m3onSecondaryContainer
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: !root.previewMode
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if ((SystemServices.mprisPlayers || []).length > 1)
                        SystemServices.cycleActivePlayer();
                    else
                        ThemeState.openBarPopup("sound", ThemeState.effectivePrimary);
                }
            }
        }
    }
}
