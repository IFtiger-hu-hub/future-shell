import QtQuick
import "../../tray/theme"
import "../../tray/services"
import "../../tray/components"

// M3 Expressive Volume & Brightness Thick Pill Sliders Card (2x2)
Rectangle {
    id: root
    property int widgetCols: 2
    property int widgetRows: 2
    property bool previewMode: false

    radius: 28
    color: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh

    readonly property real volRatio: Math.max(0, Math.min(1, SystemServices.volume))
    readonly property real brightRatio: Math.max(0, Math.min(1, SystemServices.brightness))

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        Text {
            text: "音量与亮度"
            font.family: ThemeState.uiFont
            font.pixelSize: 12
            font.weight: Font.Bold
            color: ThemeState.m3onSurfaceVariant
        }

        // 1. Thick Pill Volume Slider
        Item {
            width: parent.width
            height: (parent.height - 36) * 0.5

            Rectangle {
                anchors.fill: parent
                radius: height * 0.44
                color: ThemeState.m3primaryContainer
                clip: true

                Rectangle {
                    width: SystemServices.muted ? 0 : Math.max(parent.height * 0.88, parent.width * root.volRatio)
                    height: parent.height
                    radius: parent.radius
                    color: ThemeState.m3primary
                    Behavior on width { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                }

                // Drag to adjust volume
                MouseArea {
                    anchors.fill: parent
                    anchors.leftMargin: 38
                    enabled: !root.previewMode
                    cursorShape: Qt.PointingHandCursor
                    function applyX(mx) {
                        const r = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                        SystemServices.setVolume(r);
                    }
                    onPressed: mouse => applyX(mouse.x)
                    onPositionChanged: mouse => { if (pressed) applyX(mouse.x); }
                }

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 14
                    spacing: 8

                    Item {
                        width: 26
                        height: 26
                        anchors.verticalCenter: parent.verticalCenter

                        Md3Icon {
                            anchors.centerIn: parent
                            name: SystemServices.volumeIcon
                            size: 20
                            fill: 1.0
                            color: (!SystemServices.muted && root.volRatio > 0.22)
                                ? ThemeState.m3onPrimary
                                : ThemeState.m3onPrimaryContainer
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: !root.previewMode
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemServices.toggleMute()
                        }
                    }

                    Item { width: Math.max(1, parent.width - 84); height: 1 }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: SystemServices.muted ? "静音" : (Math.round(root.volRatio * 100) + "%")
                        font.family: ThemeState.uiFont
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        color: (!SystemServices.muted && root.volRatio > 0.80)
                            ? ThemeState.m3onPrimary
                            : ThemeState.m3onPrimaryContainer
                    }
                }
            }
        }

        // 2. Thick Pill Brightness Slider
        Item {
            width: parent.width
            height: (parent.height - 36) * 0.5

            Rectangle {
                anchors.fill: parent
                radius: height * 0.44
                color: ThemeState.m3tertiaryContainer
                clip: true

                Rectangle {
                    width: root.brightRatio <= 0.005 ? 0 : Math.max(parent.height * 0.88, parent.width * root.brightRatio)
                    height: parent.height
                    radius: parent.radius
                    color: ThemeState.m3tertiary
                    Behavior on width { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !root.previewMode
                    cursorShape: Qt.PointingHandCursor
                    function applyX(mx) {
                        const r = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                        SystemServices.setBrightness(r);
                    }
                    onPressed: mouse => applyX(mouse.x)
                    onPositionChanged: mouse => { if (pressed) applyX(mouse.x); }
                }

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 14
                    spacing: 8

                    Md3Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "brightness_6"
                        size: 20
                        fill: 1.0
                        color: root.brightRatio > 0.22
                            ? ThemeState.m3onTertiary
                            : ThemeState.m3onTertiaryContainer
                    }

                    Item { width: Math.max(1, parent.width - 78); height: 1 }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.round(root.brightRatio * 100) + "%"
                        font.family: ThemeState.uiFont
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        color: root.brightRatio > 0.80
                            ? ThemeState.m3onTertiary
                            : ThemeState.m3onTertiaryContainer
                    }
                }
            }
        }
    }
}
