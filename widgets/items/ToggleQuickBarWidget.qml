import QtQuick
import "../../tray/theme"
import "../../tray/services"
import "../../tray/components"

// M3 Expressive 3-Button Expressive Toggle Bar (3x1): Dark Mode / DND / Night Light
Rectangle {
    id: root
    property int widgetCols: 3
    property int widgetRows: 1
    property bool previewMode: false

    radius: Math.min(28, height * 0.5)
    color: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh

    Row {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 8

        // 1. Dark / Light Mode
        Rectangle {
            id: themeBtn
            readonly property bool active: !ThemeState.isLight
            width: (parent.width - 16) / 3
            height: parent.height
            radius: Math.min(22, height * 0.45)
            color: active ? ThemeState.m3primary : ThemeState.m3primaryContainer
            Behavior on color { ColorAnimation { duration: 180 } }

            Column {
                anchors.centerIn: parent
                spacing: 2
                Md3Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: themeBtn.active ? "dark_mode" : "light_mode"
                    size: 22
                    fill: 1.0
                    color: themeBtn.active ? ThemeState.m3onPrimary : ThemeState.m3onPrimaryContainer
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: themeBtn.active ? "深色" : "浅色"
                    font.family: ThemeState.uiFont
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: themeBtn.active ? ThemeState.m3onPrimary : ThemeState.m3onPrimaryContainer
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: !root.previewMode
                cursorShape: Qt.PointingHandCursor
                onClicked: ThemeState.setSetting("mode", ThemeState.isLight ? "dark" : "light")
            }
        }

        // 2. Do Not Disturb
        Rectangle {
            readonly property bool active: ThemeState.dnd
            width: (parent.width - 16) / 3
            height: parent.height
            radius: 16
            color: active ? ThemeState.m3secondary : ThemeState.m3secondaryContainer
            Behavior on color { ColorAnimation { duration: 180 } }

            Column {
                anchors.centerIn: parent
                spacing: 2
                Md3Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: active ? "do_not_disturb_on" : "notifications_active"
                    size: 22
                    fill: 1.0
                    color: active ? ThemeState.m3onSecondary : ThemeState.m3onSecondaryContainer
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: active ? "勿扰开" : "通知"
                    font.family: ThemeState.uiFont
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: active ? ThemeState.m3onSecondary : ThemeState.m3onSecondaryContainer
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: !root.previewMode
                cursorShape: Qt.PointingHandCursor
                onClicked: ThemeState.setSetting("dnd", !ThemeState.dnd)
            }
        }

        // 3. Night Light
        Rectangle {
            readonly property bool active: ThemeState.nightLight
            width: (parent.width - 16) / 3
            height: parent.height
            radius: Math.min(22, height * 0.45)
            color: active ? ThemeState.m3tertiary : ThemeState.m3tertiaryContainer
            Behavior on color { ColorAnimation { duration: 180 } }

            Column {
                anchors.centerIn: parent
                spacing: 2
                Md3Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: "bedtime"
                    size: 22
                    fill: 1.0
                    color: active ? ThemeState.m3onTertiary : ThemeState.m3onTertiaryContainer
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: active ? "夜览开" : "护眼"
                    font.family: ThemeState.uiFont
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: active ? ThemeState.m3onTertiary : ThemeState.m3onTertiaryContainer
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: !root.previewMode
                cursorShape: Qt.PointingHandCursor
                onClicked: SystemServices.toggleNightLight()
            }
        }
    }
}
