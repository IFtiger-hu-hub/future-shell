import QtQuick
import "../../tray/theme"
import "../../tray/components"
import "../../shared"
import ".."

// M3 Expressive Memory Usage Pill (2x1)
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

    readonly property int pct: SystemMonitorService.ready ? SystemMonitorService.memPercent : 48
    readonly property string detailTxt: SystemMonitorService.ready
        ? (SystemMonitorService.memUsedGb.toFixed(1) + " / " + SystemMonitorService.memTotalGb.toFixed(0) + " GB")
        : "7.8 / 16 GB"

    Column {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 12
        anchors.bottomMargin: 12
        spacing: 8

        Item {
            width: parent.width
            height: 24

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Md3Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "memory_alt"
                    size: 16
                    fill: 1.0
                    color: ThemeState.m3tertiary
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.pct + "%"
                    font.family: ThemeState.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 18
                    font.weight: Font.Bold
                    color: ThemeState.m3onSurface
                }
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: root.detailTxt
                font.family: ThemeState.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: 10
                font.weight: Font.Medium
                color: ThemeState.m3onSurfaceVariant
            }
        }

        M3SegmentedBar {
            width: parent.width
            height: Math.max(16, parent.height - 34)
            segments: 6
            spacing: 4
            progress: root.pct / 100.0
            activeColor: ThemeState.m3tertiary
            inactiveColor: ThemeState.m3tertiaryContainer
        }
    }
}
