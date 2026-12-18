import QtQuick
import QtQuick.Layouts
import "../theme"
import "../services"
import "../components"

Item {
    id: btRoot

    required property var screen
    required property string screenName
    property bool isOpen: false
    property bool hostSettled: false

    readonly property bool horizontalBar: ThemeState.edgeFor(btRoot.screenName) === "top" || ThemeState.edgeFor(btRoot.screenName) === "bottom"
    readonly property real basePopupW: ThemeState.sc(344)
    readonly property real maxPopupW: Math.max(260, (btRoot.screen ? btRoot.screen.width : 1280) - ThemeState.sc(84))
    readonly property real preferredWidth: Math.min(maxPopupW, basePopupW)
    readonly property real preferredHeight: Math.min(
        (btRoot.screen ? btRoot.screen.height : 800) - ThemeState.sc(horizontalBar ? 96 : 48),
        Math.max(ThemeState.sc(168), contentCol.implicitHeight + ThemeState.sc(28))
    )
    readonly property int preferredCornerRadius: ThemeState.sc(28)
    readonly property int preferredEdgeOffset: ThemeState.sc(18)

    onIsOpenChanged: {
        if (!isOpen && SystemServices.btAdapter && SystemServices.btAdapter.discovering) {
            SystemServices.btAdapter.discovering = false;
        }
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: ThemeState.sc(14)
        contentWidth: width
        contentHeight: contentCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: contentCol
            width: parent.width
            spacing: ThemeState.sc(10)

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: ThemeState.sc(8)

                Rectangle {
                    width: ThemeState.sc(34)
                    height: ThemeState.sc(34)
                    radius: ThemeState.sc(12)
                    color: SystemServices.btEnabled ? ThemeState.m3primaryContainer : ThemeState.wellBg
                    Md3Icon {
                        anchors.centerIn: parent
                        name: SystemServices.btIcon
                        size: ThemeState.sc(18)
                        fill: SystemServices.btConnectedDevice ? 1.0 : 0.0
                        color: SystemServices.btEnabled ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurfaceVariant
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Text {
                        text: "蓝牙"
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(15)
                        font.weight: Font.Bold
                        color: ThemeState.m3onSurface
                    }
                    Text {
                        text: !SystemServices.btEnabled
                            ? "已关闭"
                            : (SystemServices.btDiscovering ? "正在扫描附近设备..." : (SystemServices.btDeviceName || "未连接设备"))
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(11)
                        color: ThemeState.m3onSurfaceVariant
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                // Scan toggle
                Rectangle {
                    visible: SystemServices.btEnabled
                    width: ThemeState.sc(32)
                    height: ThemeState.sc(32)
                    radius: ThemeState.sc(16)
                    color: SystemServices.btDiscovering ? ThemeState.m3primaryContainer : ThemeState.wellBg
                    Md3Icon {
                        anchors.centerIn: parent
                        name: SystemServices.btDiscovering ? "bluetooth_searching" : "search"
                        size: ThemeState.sc(16)
                        color: SystemServices.btDiscovering ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurface
                    }
                    Md3StateLayer {
                        radius: ThemeState.sc(16)
                        stateColor: ThemeState.m3onSurface
                        onClicked: SystemServices.toggleBtDiscovering()
                    }
                }

                // Full QuickSettings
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
                        onClicked: ThemeState.togglePopup("quicksettings", btRoot.screenName)
                    }
                }

                Md3Switch {
                    checked: SystemServices.btEnabled
                    onToggled: SystemServices.toggleBluetooth()
                }
            }

            // Device list
            ColumnLayout {
                visible: SystemServices.btEnabled
                Layout.fillWidth: true
                spacing: ThemeState.sc(6)

                Repeater {
                    model: SystemServices.btDevices
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isConn: modelData && modelData.connected === true
                        readonly property bool isPaired: modelData && modelData.paired === true
                        readonly property int devBat: (modelData && modelData.batteryAvailable && modelData.battery !== undefined)
                            ? Math.round(modelData.battery * 100) : -1
                        Layout.fillWidth: true
                        height: ThemeState.sc(48)
                        radius: ThemeState.sc(14)
                        color: isConn ? ThemeState.m3primaryContainer : ThemeState.tileBg

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: ThemeState.sc(12)
                            anchors.rightMargin: ThemeState.sc(10)
                            spacing: ThemeState.sc(10)

                            Md3Icon {
                                name: isConn ? "bluetooth_connected" : (isPaired ? "devices" : "bluetooth")
                                size: ThemeState.sc(18)
                                fill: isConn ? 1.0 : 0.0
                                color: isConn ? ThemeState.m3onPrimaryContainer : ThemeState.m3primary
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Text {
                                    text: (modelData && (modelData.name || modelData.address)) || "未知设备"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(13)
                                    font.weight: isConn ? Font.Bold : Font.Medium
                                    color: isConn ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurface
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: isConn
                                        ? (devBat >= 0 ? ("已连接 · 电量 " + devBat + "%") : "已连接 · 点击断开")
                                        : (isPaired ? "已配对 · 点击连接" : "未配对 · 点击配对连接")
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(10.5)
                                    color: isConn ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurfaceVariant
                                    opacity: isConn ? 0.82 : 1.0
                                }
                            }

                            Rectangle {
                                visible: !isPaired
                                height: ThemeState.sc(24)
                                implicitWidth: pairLbl.implicitWidth + ThemeState.sc(14)
                                radius: ThemeState.sc(12)
                                color: ThemeState.m3secondaryContainer
                                Text {
                                    id: pairLbl
                                    anchors.centerIn: parent
                                    text: "配对"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(11)
                                    font.weight: Font.Bold
                                    color: ThemeState.m3onSecondaryContainer
                                }
                            }

                            Md3Icon {
                                visible: isConn
                                name: "check_circle"
                                size: ThemeState.sc(18)
                                fill: 1.0
                                color: ThemeState.m3onPrimaryContainer
                            }
                        }

                        Md3StateLayer {
                            radius: ThemeState.sc(14)
                            stateColor: isConn ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurface
                            onClicked: SystemServices.toggleBtDevice(modelData)
                        }
                    }
                }

                Text {
                    visible: SystemServices.btDevices.length === 0
                    Layout.fillWidth: true
                    Layout.topMargin: ThemeState.sc(8)
                    Layout.bottomMargin: ThemeState.sc(8)
                    horizontalAlignment: Text.AlignHCenter
                    text: "暂无蓝牙设备，点右上角扫描附近设备"
                    font.family: ThemeState.uiFont
                    font.pixelSize: ThemeState.sf(12)
                    color: ThemeState.m3onSurfaceVariant
                }
            }
        }
    }
}
