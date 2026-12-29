// widget: 快捷开关
// span: 2
// minSpan: 1
// priority: 65
// popup:
// desc: 深色模式 · 勿扰 · 护眼夜览一键切换

import QtQuick
import ".."
import "../../tray/theme"
import "../../tray/services"

Item {
    id: root

    property var dockView: null
    property bool vertical: false
    property int spanUnits: 2
    property int iconUnit: Config.iconSize
    property bool popupOpen: false

    function handlePrimaryClick(mx, my) {
        if (vertical || spanUnits < 2) {
            ThemeState.setSetting("mode", ThemeState.isLight ? "dark" : "light");
            return;
        }
        const ratio = vertical ? (my / Math.max(1, height)) : (mx / Math.max(1, width));
        if (ratio < 0.34)
            ThemeState.setSetting("mode", ThemeState.isLight ? "dark" : "light");
        else if (ratio < 0.67)
            ThemeState.setSetting("dnd", !ThemeState.dnd);
        else
            SystemServices.toggleNightLight();
    }

    // Horizontal 2x1 / 3x1
    Row {
        visible: !root.vertical && root.spanUnits >= 2
        anchors.fill: parent
        anchors.margins: Math.max(5, Math.round(root.iconUnit * 0.10))
        spacing: Math.max(4, Math.round(root.iconUnit * 0.08))

        Repeater {
            model: [
                { active: !ThemeState.isLight, icon: ThemeState.isLight ? "light_mode" : "dark_mode", bgOn: ThemeState.m3primary, fgOn: ThemeState.m3onPrimary, bgOff: ThemeState.m3primaryContainer, fgOff: ThemeState.m3onPrimaryContainer },
                { active: ThemeState.dnd, icon: ThemeState.dnd ? "do_not_disturb_on" : "notifications_active", bgOn: ThemeState.m3secondary, fgOn: ThemeState.m3onSecondary, bgOff: ThemeState.m3secondaryContainer, fgOff: ThemeState.m3onSecondaryContainer },
                { active: ThemeState.nightLight, icon: "bedtime", bgOn: ThemeState.m3tertiary, fgOn: ThemeState.m3onTertiary, bgOff: ThemeState.m3tertiaryContainer, fgOff: ThemeState.m3onTertiaryContainer }
            ]
            Rectangle {
                required property var modelData
                width: (parent.width - parent.spacing * 2) / 3
                height: parent.height
                radius: Math.max(10, Math.min(width, height) * 0.42)
                color: modelData.active ? modelData.bgOn : modelData.bgOff

                Text {
                    anchors.centerIn: parent
                    text: modelData.icon
                    font.family: Theme.symbolFont
                    font.pixelSize: Math.max(14, Math.round(root.iconUnit * 0.34))
                    font.variableAxes: ({ "FILL": 1.0, "wght": 500, "GRAD": 0, "opsz": 20 })
                    color: modelData.active ? modelData.fgOn : modelData.fgOff
                    renderType: Text.QtRendering
                }
            }
        }
    }

    // Compact 1x1 / Vertical
    Item {
        visible: root.vertical || root.spanUnits < 2
        anchors.fill: parent

        Rectangle {
            anchors.centerIn: parent
            width: Math.max(28, Math.round(root.iconUnit * 0.66))
            height: width
            radius: width * 0.5
            color: !ThemeState.isLight ? ThemeState.m3primary : ThemeState.m3primaryContainer

            Text {
                anchors.centerIn: parent
                text: ThemeState.isLight ? "light_mode" : "dark_mode"
                font.family: Theme.symbolFont
                font.pixelSize: Math.max(15, Math.round(parent.width * 0.54))
                font.variableAxes: ({ "FILL": 1.0, "wght": 600, "GRAD": 0, "opsz": 20 })
                color: !ThemeState.isLight ? ThemeState.m3onPrimary : ThemeState.m3onPrimaryContainer
                renderType: Text.QtRendering
            }
        }
    }
}
