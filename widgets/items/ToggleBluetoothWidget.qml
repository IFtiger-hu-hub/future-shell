import QtQuick
import "../../tray/theme"
import "../../tray/services"
import "../../tray/components"
import "../../shared"

// M3 Expressive Scalloped Bluetooth Pill Toggle (2x1) + Device List Trigger
Rectangle {
    id: root
    property int widgetCols: 2
    property int widgetRows: 1
    property bool previewMode: false

    readonly property bool on: SystemServices.btEnabled

    radius: Math.min(34, height * 0.5)
    color: root.on ? ThemeState.m3primary : (ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh)
    Behavior on color { ColorAnimation { duration: 200 } }

    MouseArea {
        anchors.fill: parent
        enabled: !root.previewMode
        cursorShape: Qt.PointingHandCursor
        onClicked: SystemServices.toggleBluetooth()
    }

    Row {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 9

        Item {
            width: Math.min(52, root.height - 18)
            height: width
            anchors.verticalCenter: parent.verticalCenter

            M3ExpressiveShape {
                anchors.fill: parent
                shapeKind: "scallop10"
                lobeDepth: 0.08
                fillColor: root.on ? ThemeState.m3onPrimary : ThemeState.m3primaryContainer
            }

            Md3Icon {
                anchors.centerIn: parent
                name: root.on ? "bluetooth" : "bluetooth_disabled"
                size: 22
                fill: 1.0
                color: root.on ? ThemeState.m3primary : ThemeState.m3onPrimaryContainer
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(36, parent.width - 102)
            spacing: 1

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: "蓝牙"
                font.family: ThemeState.uiFont
                font.pixelSize: 14
                font.weight: Font.Bold
                color: root.on ? ThemeState.m3onPrimary : ThemeState.m3onSurface
            }

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: root.on ? (SystemServices.btDeviceName || "已开启") : "已关闭"
                font.family: ThemeState.uiFont
                font.pixelSize: 10
                font.weight: Font.Medium
                color: root.on ? Qt.rgba(ThemeState.m3onPrimary.r, ThemeState.m3onPrimary.g, ThemeState.m3onPrimary.b, 0.85) : ThemeState.m3onSurfaceVariant
            }
        }

        // Open Bluetooth device picker popup
        Rectangle {
            width: 26
            height: 26
            radius: 13
            anchors.verticalCenter: parent.verticalCenter
            color: root.on
                ? Qt.rgba(ThemeState.m3onPrimary.r, ThemeState.m3onPrimary.g, ThemeState.m3onPrimary.b, 0.18)
                : ThemeState.m3surfaceContainer

            Md3Icon {
                anchors.centerIn: parent
                name: "chevron_right"
                size: 16
                color: root.on ? ThemeState.m3onPrimary : ThemeState.m3onSurfaceVariant
            }

            MouseArea {
                anchors.fill: parent
                enabled: !root.previewMode
                cursorShape: Qt.PointingHandCursor
                onClicked: ThemeState.openBarPopup("bluetooth", ThemeState.effectivePrimary)
            }
        }
    }
}
