import QtQuick
import "../../tray/theme"
import "../../tray/components"
import "../../shared"
import ".."

// M3 Expressive Disk Storage Pill (2x1)
Rectangle {
    id: root
    property int widgetCols: 2
    property int widgetRows: 1
    property bool previewMode: false

    radius: Math.min(28, height * 0.5)
    color: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh

    property bool _retained: false
    function _syncRetain() {
        const want = !previewMode;
        if (want && !_retained) {
            _retained = true;
            SystemMonitorService.retain();
        } else if (!want && _retained) {
            _retained = false;
            SystemMonitorService.release();
        }
    }
    onPreviewModeChanged: _syncRetain()
    Component.onCompleted: _syncRetain()
    Component.onDestruction: {
        if (_retained) {
            _retained = false;
            SystemMonitorService.release();
        }
    }

    readonly property string freeTxt: SystemMonitorService.ready
        ? (SystemMonitorService.diskFreeGb.toFixed(1) + " GB")
        : "64.4 GB"
    readonly property real usedRatio: SystemMonitorService.ready
        ? (SystemMonitorService.diskPercent / 100.0)
        : 0.62

    Row {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 16
        spacing: 10

        Item {
            width: 50
            height: 50
            anchors.verticalCenter: parent.verticalCenter

            M3ExpressiveShape {
                anchors.fill: parent
                shapeKind: "scallop8"
                lobeDepth: 0.08
                fillColor: ThemeState.m3primaryContainer
            }

            Md3Icon {
                anchors.centerIn: parent
                name: "hard_drive"
                size: 22
                fill: 1.0
                color: ThemeState.m3onPrimaryContainer
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(40, parent.width - 70)
            spacing: 4

            Text {
                text: root.freeTxt
                font.family: ThemeState.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: 17
                font.weight: Font.Bold
                color: ThemeState.m3onSurface
            }

            Text {
                text: "可用空间"
                font.family: ThemeState.uiFont
                font.pixelSize: 10
                font.weight: Font.Medium
                color: ThemeState.m3onSurfaceVariant
            }

            Rectangle {
                width: parent.width
                height: 7
                radius: 3.5
                color: ThemeState.m3primaryContainer

                Rectangle {
                    width: Math.max(8, parent.width * root.usedRatio)
                    height: parent.height
                    radius: 3.5
                    color: ThemeState.m3primary
                }
            }
        }
    }
}
