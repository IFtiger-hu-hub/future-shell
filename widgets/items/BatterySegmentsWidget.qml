import QtQuick
import "../../tray/theme"
import "../../tray/services"
import "../../shared"

// M3 Expressive Segmented Pill Battery (2x1) with Power Profile Quick Switch
Rectangle {
    id: root
    property int widgetCols: 2
    property int widgetRows: 1
    property bool previewMode: false

    radius: Math.min(28, height * 0.5)
    color: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh

    readonly property int pct: SystemServices.hasBattery ? SystemServices.batteryPercent : 100
    readonly property string profLabel: ({
        "power-saver": "省电",
        "balanced": "平衡",
        "performance": "性能"
    }[SystemServices.powerProfile] || "平衡")

    function cycleProfile() {
        const choices = SystemServices.powerProfileChoices || ["power-saver", "balanced", "performance"];
        if (choices.length <= 1)
            return;
        const idx = choices.indexOf(SystemServices.powerProfile);
        SystemServices.setPowerProfile(choices[(idx + 1) % choices.length]);
    }

    Column {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 11
        anchors.bottomMargin: 11
        spacing: 7

        Item {
            width: parent.width
            height: 24

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: root.pct + "%"
                font.family: ThemeState.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: 20
                font.weight: Font.Bold
                color: ThemeState.m3onSurface
            }

            // Clickable Power Profile Pill
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 20
                width: pTxt.implicitWidth + 14
                radius: 10
                color: SystemServices.powerProfile === "performance"
                    ? ThemeState.m3tertiaryContainer
                    : ThemeState.m3secondaryContainer

                Text {
                    id: pTxt
                    anchors.centerIn: parent
                    text: (SystemServices.batteryCharging ? "⚡ " : "") + root.profLabel
                    font.family: ThemeState.uiFont
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: SystemServices.powerProfile === "performance"
                        ? ThemeState.m3onTertiaryContainer
                        : ThemeState.m3onSecondaryContainer
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !root.previewMode
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.cycleProfile()
                }
            }
        }

        M3SegmentedBar {
            width: parent.width
            height: Math.max(18, parent.height - 33)
            segments: 8
            spacing: 4
            progress: root.pct / 100.0
            activeColor: root.pct <= 20 && !SystemServices.batteryCharging ? ThemeState.m3error : ThemeState.m3primary
            inactiveColor: ThemeState.m3primaryContainer
        }
    }
}
