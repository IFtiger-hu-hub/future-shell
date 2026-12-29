import QtQuick
import "../../tray/theme"
import "../../tray/components"
import "../../dock" as DockMod
import "../../shared"

// M3 Expressive Focus Pomodoro Wavy Timer (2x2) with -5m/+5m step & Reset
Rectangle {
    id: root
    property int widgetCols: 2
    property int widgetRows: 2
    property bool previewMode: false

    radius: 28
    color: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh

    readonly property bool running: DockMod.WidgetService.timerRunning
    readonly property real progress: DockMod.WidgetService.timerTotalSec > 0
        ? Math.max(0, Math.min(1, 1 - DockMod.WidgetService.timerRemainSec / DockMod.WidgetService.timerTotalSec))
        : 0

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 7

        Item {
            width: parent.width
            height: 20

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: root.running ? "专注进行中" : "番茄专注"
                font.family: ThemeState.uiFont
                font.pixelSize: 12
                font.weight: Font.Bold
                color: root.running ? ThemeState.m3tertiary : ThemeState.m3primary
            }

            // Reset button
            Rectangle {
                visible: DockMod.WidgetService.timerRemainSec !== DockMod.WidgetService.timerTotalSec
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 20
                radius: 10
                color: ThemeState.m3secondaryContainer

                Md3Icon {
                    anchors.centerIn: parent
                    name: "restart_alt"
                    size: 13
                    color: ThemeState.m3onSecondaryContainer
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !root.previewMode
                    cursorShape: Qt.PointingHandCursor
                    onClicked: DockMod.WidgetService.resetTimer()
                }
            }
        }

        Text {
            text: DockMod.WidgetService.formatDurationSec(DockMod.WidgetService.timerRemainSec)
            font.family: ThemeState.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(26, Math.round(root.width * 0.21))
            font.weight: Font.Bold
            lineHeight: 0.95
            color: ThemeState.m3onSurface
        }

        M3WavyLine {
            width: parent.width
            height: 15
            progress: root.running ? Math.max(0.08, root.progress) : 0.65
            activeColor: root.running ? ThemeState.m3tertiary : ThemeState.m3primary
            trackColor: ThemeState.m3primaryContainer
            strokeWidth: 3.2
            amplitude: 3.2
            wavelength: 15
            animated: root.running && !root.previewMode
        }

        Item {
            width: parent.width
            height: Math.max(40, root.height - 114)

            // Left: -5m / preset / +5m pill controls
            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Rectangle {
                    width: 26
                    height: 28
                    radius: 14
                    color: ThemeState.m3surfaceContainer

                    Text {
                        anchors.centerIn: parent
                        text: "-5"
                        font.family: ThemeState.uiFont
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: ThemeState.m3onSurface
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.previewMode
                        cursorShape: Qt.PointingHandCursor
                        onClicked: DockMod.WidgetService.adjustTimerMinutes(-5)
                    }
                }

                Rectangle {
                    width: presetTxt.implicitWidth + 12
                    height: 28
                    radius: 14
                    color: ThemeState.m3secondaryContainer

                    Text {
                        id: presetTxt
                        anchors.centerIn: parent
                        text: Math.round(DockMod.WidgetService.timerTotalSec / 60) + "m"
                        font.family: ThemeState.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: ThemeState.m3onSecondaryContainer
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.previewMode
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const mins = Math.round(DockMod.WidgetService.timerTotalSec / 60);
                            const next = mins === 25 ? 45 : (mins === 45 ? 15 : 25);
                            DockMod.WidgetService.setTimerPreset(next);
                        }
                    }
                }

                Rectangle {
                    width: 26
                    height: 28
                    radius: 14
                    color: ThemeState.m3surfaceContainer

                    Text {
                        anchors.centerIn: parent
                        text: "+5"
                        font.family: ThemeState.uiFont
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: ThemeState.m3onSurface
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.previewMode
                        cursorShape: Qt.PointingHandCursor
                        onClicked: DockMod.WidgetService.adjustTimerMinutes(5)
                    }
                }
            }

            // Right: Scalloped play/pause button
            Item {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 44
                height: 44

                M3ExpressiveShape {
                    anchors.fill: parent
                    shapeKind: "scallop8"
                    lobeDepth: 0.085
                    fillColor: root.running ? ThemeState.m3tertiary : ThemeState.m3primary
                }

                Md3Icon {
                    anchors.centerIn: parent
                    name: root.running ? "pause" : "play_arrow"
                    size: 22
                    fill: 1.0
                    color: root.running ? ThemeState.m3onTertiary : ThemeState.m3onPrimary
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !root.previewMode
                    cursorShape: Qt.PointingHandCursor
                    onClicked: DockMod.WidgetService.toggleTimer()
                }
            }
        }
    }
}
