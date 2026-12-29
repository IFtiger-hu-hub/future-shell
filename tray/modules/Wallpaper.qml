import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: wpWin
        required property var modelData
        screen: modelData

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        WlrLayershell.namespace: "desktop"
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        color: ThemeState.wpBase

        Image {
            anchors.fill: parent
            visible: ThemeState.wallpaperMode === "kde"
            source: (ThemeState.wallpaperMode === "kde" && ThemeState.kdeWallpaperPath) ? ("file://" + ThemeState.kdeWallpaperPath) : ""
            sourceSize: Qt.size(
                wpWin.screen ? Math.min(2560, Math.round(wpWin.screen.width)) : 1920,
                wpWin.screen ? Math.min(1600, Math.round(wpWin.screen.height)) : 1080
            )
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            // Release CPU-side QImage (~16 MiB per unique screen resolution) immediately after GPU upload
            cache: false
            smooth: true
        }

        // Lightweight native GPU-composited MD3 gradient backdrop (replaces full-screen 2D Canvas bitmap).
        Loader {
            anchors.fill: parent
            active: ThemeState.wallpaperMode === "md3"
            sourceComponent: Item {
                anchors.fill: parent
                clip: true

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop {
                            position: 0.0
                            color: ThemeState.wpBase
                            Behavior on color { ColorAnimation { duration: 350 } }
                        }
                        GradientStop {
                            position: 1.0
                            color: Qt.tint(
                                ThemeState.wpBase,
                                Qt.rgba(ThemeState.m3primaryContainer.r, ThemeState.m3primaryContainer.g, ThemeState.m3primaryContainer.b, 0.24)
                            )
                            Behavior on color { ColorAnimation { duration: 350 } }
                        }
                    }
                }

                // Soft ambient top-left accent glow
                Repeater {
                    model: [
                        { scale: 0.92, alpha: 0.14 },
                        { scale: 0.64, alpha: 0.20 },
                        { scale: 0.38, alpha: 0.24 }
                    ]
                    Rectangle {
                        required property var modelData
                        readonly property real sz: Math.max(wpWin.width, wpWin.height) * modelData.scale
                        width: sz
                        height: sz
                        radius: sz * 0.5
                        x: wpWin.width * 0.22 - sz * 0.5
                        y: wpWin.height * 0.24 - sz * 0.5
                        color: Qt.rgba(ThemeState.wpBlob1.r, ThemeState.wpBlob1.g, ThemeState.wpBlob1.b, modelData.alpha)
                        Behavior on color { ColorAnimation { duration: 350 } }
                    }
                }

                // Soft ambient bottom-right secondary glow
                Repeater {
                    model: [
                        { scale: 0.88, alpha: 0.12 },
                        { scale: 0.60, alpha: 0.18 },
                        { scale: 0.35, alpha: 0.22 }
                    ]
                    Rectangle {
                        required property var modelData
                        readonly property real sz: Math.max(wpWin.width, wpWin.height) * modelData.scale
                        width: sz
                        height: sz
                        radius: sz * 0.5
                        x: wpWin.width * 0.80 - sz * 0.5
                        y: wpWin.height * 0.76 - sz * 0.5
                        color: Qt.rgba(ThemeState.wpBlob2.r, ThemeState.wpBlob2.g, ThemeState.wpBlob2.b, modelData.alpha)
                        Behavior on color { ColorAnimation { duration: 350 } }
                    }
                }
            }
        }
    }
}
