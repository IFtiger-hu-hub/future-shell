import QtQuick
import "../../tray/theme"
import "../../tray/components"
import ".."

// M3 Expressive CPU Load, Temperature & Memory/Disk Dual-Page Monitor Card (2x2)
// Click card to toggle between CPU+Temp view and RAM+Disk view, or refresh immediately.
Rectangle {
    id: root
    property int widgetCols: 2
    property int widgetRows: 2
    property bool previewMode: false
    property bool showStorageView: false

    radius: 28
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

    readonly property int cpuPct: SystemMonitorService.ready ? SystemMonitorService.cpuPercent : 38
    readonly property int tempVal: SystemMonitorService.cpuTempC > 0 ? SystemMonitorService.cpuTempC : 42
    readonly property int memPct: SystemMonitorService.ready ? SystemMonitorService.memPercent : 48
    readonly property int diskPct: SystemMonitorService.ready ? SystemMonitorService.diskPercent : 62

    MouseArea {
        anchors.fill: parent
        enabled: !root.previewMode
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.showStorageView = !root.showStorageView;
            SystemMonitorService.refreshNow();
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        Row {
            width: parent.width
            spacing: 6

            Md3Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: root.showStorageView ? "hard_drive" : "memory"
                size: 16
                fill: 1.0
                color: ThemeState.m3primary
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(40, parent.width - 42)
                elide: Text.ElideRight
                text: root.showStorageView ? "内存与存储 (点切CPU)" : SystemMonitorService.cpuModel
                font.family: ThemeState.uiFont
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: ThemeState.m3onSurfaceVariant
            }

            Md3Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "swap_horiz"
                size: 15
                color: ThemeState.m3primary
            }
        }

        // Primary bar (CPU or RAM)
        Column {
            width: parent.width
            spacing: 6

            Item {
                width: parent.width
                height: 24

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.showStorageView ? "内存" : "CPU"
                    font.family: ThemeState.uiFont
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: ThemeState.m3onSurface
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: (root.showStorageView ? root.memPct : root.cpuPct) + "%"
                    font.family: ThemeState.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 18
                    font.weight: Font.Bold
                    color: ThemeState.m3onSurface
                }
            }

            Rectangle {
                width: parent.width
                height: 12
                radius: 6
                color: ThemeState.m3primaryContainer

                Rectangle {
                    width: Math.max(12, parent.width * ((root.showStorageView ? root.memPct : root.cpuPct) / 100.0))
                    height: parent.height
                    radius: 6
                    color: ThemeState.m3primary
                    Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                }
            }
        }

        // Bottom sub-card (Temperature or Free Disk GB)
        Rectangle {
            width: parent.width
            height: Math.max(54, root.height - 114)
            radius: 18
            color: ThemeState.m3secondaryContainer

            Column {
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0

                Text {
                    text: root.showStorageView ? "可用磁盘" : "核心温度"
                    font.family: ThemeState.uiFont
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    color: ThemeState.m3onSecondaryContainer
                    opacity: 0.78
                }

                Text {
                    text: root.showStorageView
                        ? ((SystemMonitorService.ready ? SystemMonitorService.diskFreeGb.toFixed(0) : "64") + " GB")
                        : (root.tempVal + "°C")
                    font.family: ThemeState.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 20
                    font.weight: Font.Bold
                    color: ThemeState.m3onSecondaryContainer
                }
            }

            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                width: 36
                height: 36
                radius: 14
                color: ThemeState.m3primaryContainer

                Md3Icon {
                    anchors.centerIn: parent
                    name: root.showStorageView ? "storage" : "device_thermostat"
                    size: 20
                    fill: 1.0
                    color: ThemeState.m3onPrimaryContainer
                }
            }
        }
    }
}
