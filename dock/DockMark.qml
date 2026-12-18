import QtQuick

// Brand mark: an accent tile holding a tiny glass dock with three icons.
Item {
    id: mark

    property real size: 32

    width: size
    height: size

    Rectangle {
        anchors.fill: parent
        radius: mark.size * 0.28
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.lighter(Theme.accent, 1.28) }
            GradientStop { position: 1.0; color: Qt.darker(Theme.accent, 1.25) }
        }
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.28)
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: mark.size * 0.16
        width: mark.size * 0.72
        height: mark.size * 0.26
        radius: height / 2
        color: Qt.rgba(1, 1, 1, 0.34)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.55)

        Row {
            anchors.centerIn: parent
            spacing: mark.size * 0.05
            Repeater {
                model: [0.95, 0.75, 0.95]
                Rectangle {
                    required property var modelData
                    width: mark.size * 0.13
                    height: width
                    radius: width * 0.3
                    color: Qt.rgba(1, 1, 1, Number(modelData))
                }
            }
        }
    }

    Rectangle {
        x: mark.size * 0.24
        y: mark.size * 0.2
        width: mark.size * 0.3
        height: mark.size * 0.06
        radius: height / 2
        color: Qt.rgba(1, 1, 1, 0.5)
    }
}
