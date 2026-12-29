import QtQuick
import "../../tray/theme"
import "../../tray/services"
import "../../tray/components"
import "../../shared"

// M3 Expressive Circle + Scalloped Wi-Fi Toggle (2x2) with Network Picker Trigger
Rectangle {
    id: root
    property int widgetCols: 2
    property int widgetRows: 2
    property bool previewMode: false

    readonly property bool on: SystemServices.wifiEnabled

    radius: Math.min(width, height) * 0.5
    color: root.on ? ThemeState.m3primary : (ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh)
    Behavior on color { ColorAnimation { duration: 220 } }

    MouseArea {
        anchors.fill: parent
        enabled: !root.previewMode
        cursorShape: Qt.PointingHandCursor
        onClicked: SystemServices.toggleWifi()
    }

    Column {
        anchors.centerIn: parent
        spacing: 5

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width, root.height) * 0.42
            height: width

            M3ExpressiveShape {
                anchors.fill: parent
                shapeKind: "scallop10"
                lobeDepth: 0.08
                fillColor: root.on ? ThemeState.m3onPrimary : ThemeState.m3primaryContainer
            }

            Md3Icon {
                anchors.centerIn: parent
                name: root.on ? SystemServices.wifiIcon : "wifi_off"
                size: Math.round(parent.width * 0.48)
                fill: 1.0
                color: root.on ? ThemeState.m3primary : ThemeState.m3onPrimaryContainer
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Wi-Fi"
            font.family: ThemeState.uiFont
            font.pixelSize: 15
            font.weight: Font.Bold
            color: root.on ? ThemeState.m3onPrimary : ThemeState.m3onSurface
        }

        // Clickable SSID pill -> opens Wi-Fi network selector popup
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            height: 22
            width: Math.min(root.width * 0.72, ssidRow.implicitWidth + 16)
            radius: 11
            color: root.on
                ? Qt.rgba(ThemeState.m3onPrimary.r, ThemeState.m3onPrimary.g, ThemeState.m3onPrimary.b, 0.18)
                : ThemeState.m3surfaceContainer

            Row {
                id: ssidRow
                anchors.centerIn: parent
                spacing: 3

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(root.width * 0.50, implicitWidth)
                    elide: Text.ElideRight
                    text: root.on ? (SystemServices.wifiSsid || "选择网络") : "已关闭"
                    font.family: ThemeState.uiFont
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: root.on ? ThemeState.m3onPrimary : ThemeState.m3onSurfaceVariant
                }
                Md3Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "expand_more"
                    size: 13
                    color: root.on ? ThemeState.m3onPrimary : ThemeState.m3onSurfaceVariant
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: !root.previewMode
                cursorShape: Qt.PointingHandCursor
                onClicked: ThemeState.openBarPopup("wifi", ThemeState.effectivePrimary)
            }
        }
    }
}
