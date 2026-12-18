import QtQuick
import QtQuick.Layouts
import "../theme"
import "../services"
import "../components"

Item {
    id: soundRoot

    required property var screen
    required property string screenName
    property bool isOpen: false
    property bool hostSettled: false

    readonly property bool horizontalBar: ThemeState.edgeFor(soundRoot.screenName) === "top" || ThemeState.edgeFor(soundRoot.screenName) === "bottom"
    readonly property real basePopupW: ThemeState.sc(344)
    readonly property real maxPopupW: Math.max(260, (soundRoot.screen ? soundRoot.screen.width : 1280) - ThemeState.sc(84))
    readonly property real preferredWidth: Math.min(maxPopupW, basePopupW)
    readonly property real preferredHeight: Math.min(
        (soundRoot.screen ? soundRoot.screen.height : 800) - ThemeState.sc(horizontalBar ? 96 : 48),
        Math.max(ThemeState.sc(168), contentCol.implicitHeight + ThemeState.sc(28))
    )
    readonly property int preferredCornerRadius: ThemeState.sc(28)
    readonly property int preferredEdgeOffset: ThemeState.sc(18)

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
                    color: SystemServices.muted ? ThemeState.m3errorContainer : ThemeState.m3primaryContainer
                    Md3Icon {
                        anchors.centerIn: parent
                        name: SystemServices.volumeIcon
                        size: ThemeState.sc(18)
                        fill: SystemServices.muted ? 1.0 : 0.0
                        color: SystemServices.muted ? ThemeState.m3onErrorContainer : ThemeState.m3onPrimaryContainer
                    }
                    Md3StateLayer {
                        radius: ThemeState.sc(12)
                        stateColor: ThemeState.m3onSurface
                        onClicked: SystemServices.toggleMute()
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Text {
                        text: "声音输出"
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(15)
                        font.weight: Font.Bold
                        color: ThemeState.m3onSurface
                    }
                    Text {
                        text: SystemServices.muted ? "已静音" : ("当前音量 " + Math.round(SystemServices.volume * 100) + "%")
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(11)
                        color: ThemeState.m3onSurfaceVariant
                    }
                }

                // Mic mute quick button
                Rectangle {
                    width: ThemeState.sc(32)
                    height: ThemeState.sc(32)
                    radius: ThemeState.sc(16)
                    color: SystemServices.micMuted ? ThemeState.m3errorContainer : ThemeState.wellBg
                    Md3Icon {
                        anchors.centerIn: parent
                        name: SystemServices.micMuted ? "mic_off" : "mic"
                        size: ThemeState.sc(16)
                        fill: SystemServices.micMuted ? 1.0 : 0.0
                        color: SystemServices.micMuted ? ThemeState.m3onErrorContainer : ThemeState.m3onSurface
                    }
                    Md3StateLayer {
                        radius: ThemeState.sc(16)
                        stateColor: ThemeState.m3onSurface
                        onClicked: SystemServices.toggleMicMute()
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
                        onClicked: ThemeState.togglePopup("quicksettings", soundRoot.screenName)
                    }
                }
            }

            // Master volume slider
            Md3Slider {
                Layout.fillWidth: true
                icon: SystemServices.volumeIcon
                label: "主音量"
                value: SystemServices.muted ? 0.0 : Math.min(1.0, SystemServices.volume)
                iconClickable: true
                onIconClicked: SystemServices.toggleMute()
                onMoved: v => SystemServices.setVolume(v)
            }

            // Output device switcher
            Text {
                visible: SystemServices.audioSinks.length > 0
                text: "输出设备"
                font.family: ThemeState.uiFont
                font.pixelSize: ThemeState.sf(11.5)
                font.weight: Font.DemiBold
                color: ThemeState.m3onSurfaceVariant
                Layout.leftMargin: ThemeState.sc(4)
            }

            ColumnLayout {
                visible: SystemServices.audioSinks.length > 0
                Layout.fillWidth: true
                spacing: ThemeState.sc(6)

                Repeater {
                    model: SystemServices.audioSinks
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isDefault: SystemServices.audioSink && modelData && SystemServices.audioSink.id === modelData.id
                        readonly property string devName: (modelData && (modelData.nickname || modelData.description || modelData.name)) || "音频设备"
                        Layout.fillWidth: true
                        height: ThemeState.sc(44)
                        radius: ThemeState.sc(14)
                        color: isDefault ? ThemeState.m3primaryContainer : ThemeState.tileBg

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: ThemeState.sc(12)
                            anchors.rightMargin: ThemeState.sc(10)
                            spacing: ThemeState.sc(10)

                            Md3Icon {
                                name: devName.toLowerCase().indexOf("head") !== -1 || devName.toLowerCase().indexOf("bt") !== -1
                                    ? "headphones" : "speaker"
                                size: ThemeState.sc(18)
                                color: isDefault ? ThemeState.m3onPrimaryContainer : ThemeState.m3primary
                            }

                            Text {
                                Layout.fillWidth: true
                                text: devName
                                font.family: ThemeState.uiFont
                                font.pixelSize: ThemeState.sf(12.5)
                                font.weight: isDefault ? Font.Bold : Font.Medium
                                color: isDefault ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurface
                                elide: Text.ElideRight
                            }

                            Md3Icon {
                                visible: isDefault
                                name: "check_circle"
                                size: ThemeState.sc(17)
                                fill: 1.0
                                color: ThemeState.m3onPrimaryContainer
                            }
                        }

                        Md3StateLayer {
                            radius: ThemeState.sc(14)
                            stateColor: isDefault ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurface
                            onClicked: SystemServices.setDefaultAudioSink(modelData)
                        }
                    }
                }
            }
        }
    }
}
