import QtQuick
import "../../tray/theme"
import "../../tray/services"
import "../../tray/components"

// M3 Expressive Vertical Liquid-Fill Battery Pill (1x2)
Rectangle {
    id: root
    property int widgetCols: 1
    property int widgetRows: 2
    property bool previewMode: false

    radius: Math.min(34, width * 0.44)
    color: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh
    clip: true

    readonly property int pct: SystemServices.hasBattery ? SystemServices.batteryPercent : 100
    readonly property real fillRatio: Math.max(0.14, Math.min(1.0, pct / 100.0))

    // Filled liquid bar at bottom
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 6
        height: Math.max(36, (parent.height - 12) * root.fillRatio)
        radius: Math.max(14, root.radius - 6)
        color: root.pct <= 20 && !SystemServices.batteryCharging ? ThemeState.m3error : ThemeState.m3primary

        Behavior on height { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            text: root.pct + "%"
            font.family: ThemeState.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: 15
            font.weight: Font.Bold
            color: ThemeState.m3onPrimary
        }
    }

    // Top bolt icon
    Md3Icon {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 16
        name: SystemServices.batteryCharging ? "bolt" : "battery_std"
        size: 22
        fill: 1.0
        color: root.fillRatio > 0.80 ? ThemeState.m3onPrimary : ThemeState.m3primary
    }
}
