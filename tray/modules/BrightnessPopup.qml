import QtQuick
import QtQuick.Layouts
import "../theme"
import "../services"
import "../components"

Item {
    id: brightRoot

    required property var screen
    required property string screenName
    property bool isOpen: false
    property bool hostSettled: false

    readonly property bool horizontalBar: ThemeState.edgeFor(brightRoot.screenName) === "top" || ThemeState.edgeFor(brightRoot.screenName) === "bottom"
    readonly property real basePopupW: ThemeState.sc(344)
    readonly property real maxPopupW: Math.max(260, (brightRoot.screen ? brightRoot.screen.width : 1280) - ThemeState.sc(84))
    readonly property real preferredWidth: Math.min(maxPopupW, basePopupW)
    readonly property real preferredHeight: Math.min(
        (brightRoot.screen ? brightRoot.screen.height : 800) - ThemeState.sc(horizontalBar ? 96 : 48),
        Math.max(ThemeState.sc(150), contentCol.implicitHeight + ThemeState.sc(28))
    )
    readonly property int preferredCornerRadius: ThemeState.sc(28)
    readonly property int preferredEdgeOffset: ThemeState.sc(18)

    onIsOpenChanged: {
        if (isOpen)
            SystemServices.refreshBrightness();
    }
    Component.onCompleted: {
        if (isOpen)
            SystemServices.refreshBrightness();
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
                    color: ThemeState.nightLight ? ThemeState.m3tertiaryContainer : ThemeState.m3primaryContainer
                    Md3Icon {
                        anchors.centerIn: parent
                        name: ThemeState.nightLight ? "bedtime" : "light_mode"
                        size: ThemeState.sc(18)
                        fill: ThemeState.nightLight ? 1.0 : 0.0
                        color: ThemeState.nightLight ? ThemeState.m3onTertiaryContainer : ThemeState.m3onPrimaryContainer
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Text {
                        text: "屏幕亮度"
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(15)
                        font.weight: Font.Bold
                        color: ThemeState.m3onSurface
                    }
                    Text {
                        text: SystemServices.displayBrightnessList.length > 1
                            ? ("已检测到 " + SystemServices.displayBrightnessList.length + " 块显示器")
                            : (ThemeState.nightLight ? "夜间护眼已开启" : ("当前亮度 " + Math.round(SystemServices.brightness * 100) + "%"))
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(11)
                        color: ThemeState.m3onSurfaceVariant
                    }
                }

                // Refresh displays
                Rectangle {
                    width: ThemeState.sc(32)
                    height: ThemeState.sc(32)
                    radius: ThemeState.sc(16)
                    color: ThemeState.wellBg
                    Md3Icon {
                        anchors.centerIn: parent
                        name: "refresh"
                        size: ThemeState.sc(16)
                        color: ThemeState.m3onSurface
                    }
                    Md3StateLayer {
                        radius: ThemeState.sc(16)
                        stateColor: ThemeState.m3onSurface
                        onClicked: SystemServices.refreshBrightness()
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
                        onClicked: ThemeState.togglePopup("quicksettings", brightRoot.screenName)
                    }
                }
            }

            // Multi-monitor brightness sliders stack
            ColumnLayout {
                Layout.fillWidth: true
                spacing: ThemeState.sc(4)

                Repeater {
                    model: SystemServices.displayBrightnessList
                    delegate: Md3Slider {
                        required property var modelData
                        required property int index
                        readonly property int total: SystemServices.displayBrightnessList.length
                        Layout.fillWidth: true
                        throttleMs: 70
                        topRadius: index === 0 ? ThemeState.sc(18) : ThemeState.sc(8)
                        bottomRadius: index === total - 1 ? ThemeState.sc(18) : ThemeState.sc(8)
                        icon: modelData.internal ? "brightness_6" : "desktop_windows"
                        label: modelData.internal
                            ? "内置屏幕"
                            : ("外接显示器 · " + (modelData.label || "Display"))
                        value: SystemServices.displayRatios[modelData.id] !== undefined
                            ? SystemServices.displayRatios[modelData.id]
                            : (modelData.ratio !== undefined ? modelData.ratio : 1.0)
                        onMoved: v => SystemServices.setDisplayBrightness(modelData.id, v)
                    }
                }

                Md3Slider {
                    visible: SystemServices.displayBrightnessList.length === 0
                    Layout.fillWidth: true
                    icon: "brightness_6"
                    label: "屏幕亮度"
                    value: SystemServices.brightness
                    onMoved: v => SystemServices.setBrightness(v)
                }
            }

            // Night Light quick toggle card
            Rectangle {
                Layout.fillWidth: true
                height: ThemeState.sc(50)
                radius: ThemeState.sc(16)
                color: ThemeState.nightLight ? ThemeState.m3tertiaryContainer : ThemeState.tileBg

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: ThemeState.sc(12)
                    anchors.rightMargin: ThemeState.sc(10)
                    spacing: ThemeState.sc(10)

                    Md3Icon {
                        name: "bedtime"
                        size: ThemeState.sc(18)
                        fill: ThemeState.nightLight ? 1.0 : 0.0
                        color: ThemeState.nightLight ? ThemeState.m3onTertiaryContainer : ThemeState.m3primary
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            text: "夜间护眼颜色"
                            font.family: ThemeState.uiFont
                            font.pixelSize: ThemeState.sf(13)
                            font.weight: Font.Medium
                            color: ThemeState.nightLight ? ThemeState.m3onTertiaryContainer : ThemeState.m3onSurface
                        }
                        Text {
                            text: ThemeState.nightLight ? "已开启 · 降低蓝光" : "已关闭"
                            font.family: ThemeState.uiFont
                            font.pixelSize: ThemeState.sf(10.5)
                            color: ThemeState.nightLight ? ThemeState.m3onTertiaryContainer : ThemeState.m3onSurfaceVariant
                            opacity: ThemeState.nightLight ? 0.82 : 1.0
                        }
                    }

                    Md3Switch {
                        checked: ThemeState.nightLight
                        onToggled: SystemServices.toggleNightLight()
                    }
                }
            }
        }
    }
}
