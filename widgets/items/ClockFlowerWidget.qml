import QtQuick
import "../../tray/theme"
import "../../dock" as DockMod
import "../../shared"

// M3 Expressive Scalloped Analog Clock (2x2)
Item {
    id: root
    property int widgetCols: 2
    property int widgetRows: 2
    property bool previewMode: false

    readonly property var nowDate: DockMod.WidgetService.now
    readonly property int hourVal: nowDate ? nowDate.getHours() : 10
    readonly property int minVal: nowDate ? nowDate.getMinutes() : 10
    readonly property real hourAngle: ((hourVal % 12) + minVal / 60.0) * 30.0
    readonly property real minAngle: minVal * 6.0
    readonly property string dateChipText: nowDate
        ? ((nowDate.getMonth() + 1) + "/" + nowDate.getDate() + " " + DockMod.WidgetService.weekdayText)
        : "周四"

    M3ExpressiveShape {
        anchors.fill: parent
        shapeKind: "scallop10"
        lobeDepth: 0.068
        fillColor: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh
    }

    // Hour dots around dial
    Repeater {
        model: 12
        Rectangle {
            required property int index
            readonly property real rad: (index * 30 - 90) * Math.PI / 180
            readonly property real dist: Math.min(root.width, root.height) * 0.34
            readonly property bool cardinal: index % 3 === 0
            width: cardinal ? 6 : 3.5
            height: width
            radius: width * 0.5
            x: root.width * 0.5 + Math.cos(rad) * dist - width * 0.5
            y: root.height * 0.5 + Math.sin(rad) * dist - height * 0.5
            color: cardinal ? ThemeState.m3primary : Qt.rgba(ThemeState.m3onSurfaceVariant.r, ThemeState.m3onSurfaceVariant.g, ThemeState.m3onSurfaceVariant.b, 0.45)
        }
    }

    // Hour hand (thick pill)
    Rectangle {
        width: Math.max(6, root.width * 0.044)
        height: Math.min(root.width, root.height) * 0.25
        radius: width * 0.5
        color: ThemeState.m3onSurface
        x: root.width * 0.5 - width * 0.5
        y: root.height * 0.5 - height + width * 0.5
        transformOrigin: Item.Bottom
        rotation: root.hourAngle
        antialiasing: true
    }

    // Minute hand (primary accent pill)
    Rectangle {
        width: Math.max(5, root.width * 0.036)
        height: Math.min(root.width, root.height) * 0.33
        radius: width * 0.5
        color: ThemeState.m3primary
        x: root.width * 0.5 - width * 0.5
        y: root.height * 0.5 - height + width * 0.5
        transformOrigin: Item.Bottom
        rotation: root.minAngle
        antialiasing: true
    }

    // Center hub dot
    Rectangle {
        anchors.centerIn: parent
        width: 11
        height: 11
        radius: 5.5
        color: ThemeState.m3tertiary
    }

    // Bottom expressive date pill
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.round(root.height * 0.14)
        width: chipTxt.implicitWidth + 14
        height: 20
        radius: 10
        color: ThemeState.m3primaryContainer

        Text {
            id: chipTxt
            anchors.centerIn: parent
            text: root.dateChipText
            font.family: ThemeState.uiFont
            font.pixelSize: 10
            font.weight: Font.Bold
            color: ThemeState.m3onPrimaryContainer
        }
    }
}
