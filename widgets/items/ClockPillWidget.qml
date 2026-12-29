import QtQuick
import "../../tray/theme"
import "../../dock" as DockMod

// M3 Expressive Stacked Pill Digital Clock (2x2)
Rectangle {
    id: root
    property int widgetCols: 2
    property int widgetRows: 2
    property bool previewMode: false

    radius: 28
    color: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh

    Column {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        Rectangle {
            width: parent.width
            height: (parent.height - 28) * 0.5
            radius: 18
            color: ThemeState.m3primary

            Text {
                anchors.centerIn: parent
                text: DockMod.WidgetService.hh
                font.family: ThemeState.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(24, Math.round(parent.height * 0.62))
                font.weight: Font.Bold
                color: ThemeState.m3onPrimary
            }
        }

        Rectangle {
            width: parent.width
            height: (parent.height - 28) * 0.5
            radius: 18
            color: ThemeState.m3primaryContainer

            Text {
                anchors.centerIn: parent
                text: DockMod.WidgetService.mm
                font.family: ThemeState.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(24, Math.round(parent.height * 0.62))
                font.weight: Font.Bold
                color: ThemeState.m3onPrimaryContainer
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: DockMod.WidgetService.weekdayText + " · " + DockMod.WidgetService.todayLunar.badgeText
            font.family: ThemeState.uiFont
            font.pixelSize: 12
            font.weight: Font.DemiBold
            color: ThemeState.m3onSurfaceVariant
        }
    }
}
