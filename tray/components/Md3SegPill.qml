import QtQuick
import QtQuick.Layouts
import "../theme"

// SegPill inside R1 = 18 theme card (P1 = 10 => R2 = 10, inner margin 3 => pill R3 = 7 concentric!)
Rectangle {
    id: seg
    property string leftLabel: ""
    property string rightLabel: ""
    property bool isRight: false
    signal picked(bool right)

    height: ThemeState.sc(32)
    radius: ThemeState.sc(10)
    color: ThemeState.wellInCardBg

    Md3LiquidSegIndicator {
        anchors.fill: parent
        anchors.margins: 3
        count: 2
        activeIndex: seg.isRight ? 1 : 0
        pillRadius: ThemeState.sc(7)
        pillColor: ThemeState.m3primary
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 3
        spacing: 2

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            RowLayout {
                anchors.centerIn: parent
                spacing: ThemeState.sc(3)
                Md3Icon { visible: !seg.isRight; name: "check"; size: ThemeState.sc(13); weight: 700; color: ThemeState.m3onPrimary }
                Text {
                    text: seg.leftLabel
                    font.family: ThemeState.uiFont
                    font.pixelSize: ThemeState.sf(11)
                    font.weight: !seg.isRight ? Font.DemiBold : Font.Medium
                    color: !seg.isRight ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                }
            }

            Md3StateLayer {
                radius: ThemeState.sc(7)
                stateColor: !seg.isRight ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                onClicked: seg.picked(false)
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            RowLayout {
                anchors.centerIn: parent
                spacing: ThemeState.sc(3)
                Md3Icon { visible: seg.isRight; name: "check"; size: ThemeState.sc(13); weight: 700; color: ThemeState.m3onPrimary }
                Text {
                    text: seg.rightLabel
                    font.family: ThemeState.uiFont
                    font.pixelSize: ThemeState.sf(11)
                    font.weight: seg.isRight ? Font.DemiBold : Font.Medium
                    color: seg.rightLabel !== "" && seg.isRight ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                }
            }

            Md3StateLayer {
                radius: ThemeState.sc(7)
                stateColor: seg.isRight ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                onClicked: seg.picked(true)
            }
        }
    }
}
