import QtQuick
import "../../tray/theme"
import "../../tray/components"
import "../../dock" as DockMod
import ".."

// Tactile Bento Split-Flap Mechanical Calendar Day Card (2x2)
// Layered paper-pad sheets, weekday + month/lunar header, giant centered blue numeral
// bisected by a horizontal split-flap hinge with left/right metallic ring eyelets.
BentoCard {
    id: root
    widgetCols: 2
    widgetRows: 2

    property int dayOffset: 0
    property real flipScale: 1.0
    property real flipShade: 0.0

    readonly property var baseNow: DockMod.WidgetService.now || new Date()
    readonly property var displayDate: {
        const d = new Date(baseNow.getFullYear(), baseNow.getMonth(), baseNow.getDate());
        d.setDate(d.getDate() + root.dayOffset);
        return d;
    }

    onDisplayDateChanged: {
        if (!root.previewMode)
            DockMod.WidgetService.ensureHolidaysForYear(displayDate.getFullYear());
    }

    readonly property int dayNum: displayDate.getDate()
    readonly property int monthNum: displayDate.getMonth() + 1
    readonly property string weekdayStr: DockMod.WidgetService.weekdayNames[displayDate.getDay()] || ""
    readonly property var lunar: {
        DockMod.WidgetService.holidayDataRevision;
        return DockMod.WidgetService.lunarForDate(displayDate);
    }

    function flipTo(delta) {
        if (delta === 0)
            root.dayOffset = 0;
        else
            root.dayOffset += delta;
        flipAnim.restart();
    }

    SequentialAnimation {
        id: flipAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "flipScale"; from: 1.0; to: 0.86; duration: 95; easing.type: Easing.InQuad }
            NumberAnimation { target: root; property: "flipShade"; from: 0.0; to: 0.16; duration: 95 }
        }
        ParallelAnimation {
            NumberAnimation { target: root; property: "flipScale"; from: 0.86; to: 1.0; duration: 155; easing.type: Easing.OutBack }
            NumberAnimation { target: root; property: "flipShade"; from: 0.16; to: 0.0; duration: 155 }
        }
    }

    // Bottom stacked paper-pad sheet 2 (deepest)
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        anchors.bottomMargin: 6
        height: 18
        radius: 11
        color: root.isLight ? "#F5F6F8" : "#1F2229"
        border.width: 1
        border.color: root.borderColor
    }

    // Bottom stacked paper-pad sheet 1 (middle)
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 13
        anchors.rightMargin: 13
        anchors.bottomMargin: 9
        height: 20
        radius: 13
        color: root.isLight ? "#FAFBFD" : "#22262E"
        border.width: 1
        border.color: root.borderColor
    }

    // Main split-flap inner calendar sheet
    Rectangle {
        id: flapSheet
        anchors.fill: parent
        anchors.margins: 9
        anchors.bottomMargin: 13
        radius: 15
        color: root.surfaceColor
        border.width: 1
        border.color: root.borderColor
        clip: true

        // Top row: Weekday (+ statutory holiday tag) on left, Month / Today button on right
        Item {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 10
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            height: 20
            z: 4

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.weekdayStr
                    font.family: ThemeState.uiFont
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    color: (root.displayDate.getDay() === 0 || root.displayDate.getDay() === 6) ? root.accentBlue : root.inkColor
                }

                Rectangle {
                    visible: root.lunar.holidayTag !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    radius: 5
                    color: root.lunar.isMakeupWork ? root.accentRedSoft : root.accentGreenSoft

                    Text {
                        anchors.centerIn: parent
                        text: root.lunar.holidayTag
                        font.family: ThemeState.uiFont
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        color: root.lunar.isMakeupWork ? root.accentRed : root.accentGreen
                    }
                }
            }

            // Month label (or "回今天" pill when inspecting another date)
            Rectangle {
                visible: root.dayOffset !== 0 && !root.previewMode
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 18
                width: todayTxt.implicitWidth + 12
                radius: 9
                color: root.isLight ? "#111315" : "#F4F5F7"

                Text {
                    id: todayTxt
                    anchors.centerIn: parent
                    text: "回今天"
                    font.family: ThemeState.uiFont
                    font.pixelSize: 9
                    font.weight: Font.Bold
                    color: root.isLight ? "#FFFFFF" : "#111315"
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.flipTo(0)
                }
            }

            Text {
                visible: root.dayOffset === 0 || root.previewMode
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: root.monthNum + "月"
                font.family: ThemeState.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: root.mutedColor
            }
        }

        // Giant centered Split-Flap Numeral stage
        Item {
            id: flapCenter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.topMargin: 24
            anchors.bottomMargin: 18

            transform: Scale {
                origin.x: flapCenter.width * 0.5
                origin.y: flapCenter.height * 0.5
                yScale: root.flipScale
            }

            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 1
                text: String(root.dayNum)
                font.family: ThemeState.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: 72
                font.weight: Font.Black
                color: root.accentBlue
            }

            // Upper-half fold shadow during flip transition
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: parent.height * 0.5
                color: "#000000"
                opacity: root.flipShade
            }

            // Mechanical horizontal split-flap hinge line slicing right across the numeral
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                height: 2
                color: root.surfaceColor
            }
            Rectangle {
                anchors.top: parent.verticalCenter
                anchors.topMargin: 1
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: root.isLight ? Qt.rgba(0, 0, 0, 0.09) : Qt.rgba(0, 0, 0, 0.42)
            }

            // Left mechanical ring eyelet
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 7
                width: 11
                height: 11
                radius: 5.5
                color: root.surfaceColor
                border.width: 2.2
                border.color: root.isLight ? "#C5CCD6" : "#4B5362"
            }

            // Right mechanical ring eyelet
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                anchors.rightMargin: 7
                width: 11
                height: 11
                radius: 5.5
                color: root.surfaceColor
                border.width: 2.2
                border.color: root.isLight ? "#C5CCD6" : "#4B5362"
            }
        }

        // Bottom subtle lunar / festival caption
        Text {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: 7
            width: parent.width - 24
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: {
                const l = root.lunar;
                const extra = l.festival || l.term || (l.isHolidayOff ? l.holidayName : "");
                return l.monthText + l.dayText + (extra ? (" · " + extra) : "");
            }
            font.family: ThemeState.uiFont
            font.pixelSize: 10
            font.weight: root.lunar.isHighlight ? Font.Bold : Font.Medium
            color: root.lunar.isHighlight ? root.accentBlue : root.faintColor
            z: 4
        }

        // Left / Right click & mouse-wheel flip interaction
        MouseArea {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.topMargin: 30
            enabled: !root.previewMode
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.x < width * 0.48)
                    root.flipTo(-1);
                else
                    root.flipTo(1);
            }
            onWheel: wheel => {
                if (wheel.angleDelta.y > 0)
                    root.flipTo(-1);
                else if (wheel.angleDelta.y < 0)
                    root.flipTo(1);
            }
        }
    }
}
