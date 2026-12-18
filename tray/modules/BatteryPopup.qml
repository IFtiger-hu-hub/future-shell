import QtQuick
import QtQuick.Layouts
import "../theme"
import "../services"
import "../components"

Item {
    id: batRoot

    required property var screen
    required property string screenName
    property bool isOpen: false
    property bool hostSettled: false

    readonly property bool horizontalBar: ThemeState.edgeFor(batRoot.screenName) === "top" || ThemeState.edgeFor(batRoot.screenName) === "bottom"
    readonly property real basePopupW: ThemeState.sc(328)
    readonly property real maxPopupW: Math.max(250, (batRoot.screen ? batRoot.screen.width : 1280) - ThemeState.sc(84))
    readonly property real preferredWidth: Math.min(maxPopupW, basePopupW)
    readonly property real preferredHeight: Math.min(
        (batRoot.screen ? batRoot.screen.height : 800) - ThemeState.sc(horizontalBar ? 96 : 48),
        Math.max(ThemeState.sc(150), contentCol.implicitHeight + ThemeState.sc(28))
    )
    readonly property int preferredCornerRadius: ThemeState.sc(28)
    readonly property int preferredEdgeOffset: ThemeState.sc(18)

    onIsOpenChanged: {
        if (isOpen)
            SystemServices.refreshPowerProfile();
    }
    Component.onCompleted: {
        if (isOpen)
            SystemServices.refreshPowerProfile();
    }

    ColumnLayout {
        id: contentCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: ThemeState.sc(14)
        spacing: ThemeState.sc(12)

        // Hero battery header
        RowLayout {
            Layout.fillWidth: true
            spacing: ThemeState.sc(10)

            Rectangle {
                width: ThemeState.sc(42)
                height: ThemeState.sc(42)
                radius: ThemeState.sc(14)
                color: SystemServices.batteryCharging ? ThemeState.m3tertiaryContainer : ThemeState.m3primaryContainer
                Md3Icon {
                    anchors.centerIn: parent
                    name: SystemServices.batteryIcon
                    size: ThemeState.sc(22)
                    fill: SystemServices.batteryCharging ? 1.0 : 0.0
                    color: SystemServices.batteryCharging ? ThemeState.m3onTertiaryContainer : ThemeState.m3onPrimaryContainer
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                RowLayout {
                    spacing: ThemeState.sc(6)
                    Text {
                        text: SystemServices.batteryPercent + "%"
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(22)
                        font.weight: Font.Bold
                        color: ThemeState.m3onSurface
                    }
                    Rectangle {
                        visible: SystemServices.batteryHealthPercent > 0
                        height: ThemeState.sc(20)
                        implicitWidth: healthTxt.implicitWidth + ThemeState.sc(10)
                        radius: ThemeState.sc(10)
                        color: ThemeState.wellBg
                        Text {
                            id: healthTxt
                            anchors.centerIn: parent
                            text: "健康 " + SystemServices.batteryHealthPercent + "%"
                            font.family: ThemeState.uiFont
                            font.pixelSize: ThemeState.sf(10)
                            color: ThemeState.m3onSurfaceVariant
                        }
                    }
                }
                Text {
                    text: SystemServices.batteryStatusText || (SystemServices.batteryCharging ? "正在充电" : "使用电池")
                    font.family: ThemeState.uiFont
                    font.pixelSize: ThemeState.sf(11.5)
                    color: ThemeState.m3onSurfaceVariant
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            Rectangle {
                width: ThemeState.sc(32)
                height: ThemeState.sc(32)
                radius: ThemeState.sc(16)
                color: ThemeState.wellBg
                Md3Icon {
                    anchors.centerIn: parent
                    name: "tune"
                    size: ThemeState.sc(16)
                    color: ThemeState.m3onSurface
                }
                Md3StateLayer {
                    radius: ThemeState.sc(16)
                    stateColor: ThemeState.m3onSurface
                    onClicked: ThemeState.togglePopup("quicksettings", batRoot.screenName)
                }
            }
        }

        // Power profile 3-way selector
        ColumnLayout {
            Layout.fillWidth: true
            spacing: ThemeState.sc(6)

            Text {
                text: "电源模式"
                font.family: ThemeState.uiFont
                font.pixelSize: ThemeState.sf(11.5)
                font.weight: Font.DemiBold
                color: ThemeState.m3onSurfaceVariant
                Layout.leftMargin: ThemeState.sc(4)
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: ThemeState.sc(6)

                Repeater {
                    model: [
                        { id: "power-saver", label: "节能", icon: "eco" },
                        { id: "balanced", label: "平衡", icon: "balance" },
                        { id: "performance", label: "性能", icon: "bolt" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool selected: SystemServices.powerProfile === modelData.id
                        Layout.fillWidth: true
                        height: ThemeState.sc(52)
                        radius: ThemeState.sc(14)
                        color: selected ? ThemeState.m3primaryContainer : ThemeState.tileBg

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: ThemeState.sc(2)
                            Md3Icon {
                                Layout.alignment: Qt.AlignHCenter
                                name: modelData.icon
                                size: ThemeState.sc(18)
                                fill: selected ? 1.0 : 0.0
                                color: selected ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurfaceVariant
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.label
                                font.family: ThemeState.uiFont
                                font.pixelSize: ThemeState.sf(11.5)
                                font.weight: selected ? Font.Bold : Font.Medium
                                color: selected ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurface
                            }
                        }

                        Md3StateLayer {
                            radius: ThemeState.sc(14)
                            stateColor: selected ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurface
                            onClicked: SystemServices.setPowerProfile(modelData.id)
                        }
                    }
                }
            }
        }
    }
}
