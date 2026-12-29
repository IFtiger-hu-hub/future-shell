import QtQuick
import "../../tray/theme"
import "../../tray/services"
import "../../tray/components"
import "../../shared"

// M3 Expressive Segmented Ring Battery & Bluetooth Device (2x2)
Rectangle {
    id: root
    property int widgetCols: 2
    property int widgetRows: 2
    property bool previewMode: false

    radius: Math.min(width, height) * 0.5
    color: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh

    readonly property int pct: SystemServices.hasBattery ? SystemServices.batteryPercent : 100
    readonly property string subLabel: SystemServices.btDeviceName !== ""
        ? SystemServices.btDeviceName
        : (SystemServices.batteryCharging ? "充电中" : "设备正常")

    M3RingProgress {
        anchors.fill: parent
        anchors.margins: 10
        segments: 12
        strokeWidth: 10
        progress: root.pct / 100.0
        activeColor: ThemeState.m3primary
        trackColor: ThemeState.m3primaryContainer
    }

    Column {
        anchors.centerIn: parent
        spacing: 2

        Md3Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: SystemServices.btDeviceName !== "" ? "headphones" : SystemServices.batteryIcon
            size: 22
            fill: 1.0
            color: ThemeState.m3primary
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.pct + "%"
            font.family: ThemeState.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: 26
            font.weight: Font.Bold
            lineHeight: 0.95
            color: ThemeState.m3onSurface
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(40, root.width * 0.58)
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: root.subLabel
            font.family: ThemeState.uiFont
            font.pixelSize: 10
            font.weight: Font.Medium
            color: ThemeState.m3onSurfaceVariant
        }
    }
}
