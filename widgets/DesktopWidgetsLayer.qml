import QtQuick
import Quickshell
import Quickshell.Wayland
import "../tray/theme"
import "../tray/components"
import "../dock" as DockMod

// Wayland WlrLayer.Bottom desktop widgets canvas.
// Always sits beneath regular application windows, with precise per-widget input Regions
// so blank wallpaper space passes clicks straight through to the desktop.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: canvasWin
        required property var modelData
        screen: modelData

        readonly property string screenName: screen ? screen.name : "0"
        readonly property var screenInstances: {
            DesktopWidgetManager.instances;
            ThemeState.effectivePrimary;
            return DesktopWidgetManager.instancesForScreen(canvasWin.screenName);
        }
        property bool anyDragging: false
        onScreenInstancesChanged: {
            if (anyDragging)
                anyDragging = false;
        }

        // Only map a Wayland Bottom-layer surface on screens that actually host desktop widgets (or during layout edit)
        visible: canvasWin.screenInstances.length > 0 || DesktopWidgetManager.editMode

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        WlrLayershell.namespace: "desktop-widgets"
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.keyboardFocus: DesktopWidgetManager.wantKeyboardFocus ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        readonly property rect _emptyRect: Qt.rect(0, 0, 0, 0)
        readonly property var widgetRects: {
            DesktopWidgetManager.globalScale;
            ThemeState.uiScale;
            ThemeState.barHideMode;
            ThemeState.barEdge;
            ThemeState.screenEdges;
            ThemeState.displayProfiles;
            DockMod.Config.hideMode;
            DockMod.Config.screenHideModes;
            DockMod.Config.position;
            DockMod.Config.screenPositions;
            DockMod.Config.iconSize;
            DockMod.Config.screenIconSizes;
            const list = canvasWin.screenInstances;
            const out = [];
            if (!list || list.length === 0)
                return out;
            const pad = 16;
            const cw = canvasWin.width;
            const ch = canvasWin.height;
            for (let i = 0; i < list.length; i++) {
                const it = list[i];
                const w = DesktopWidgetManager.effectiveWidth(it, cw, ch);
                const h = DesktopWidgetManager.effectiveHeight(it, cw, ch);
                const pos = DesktopWidgetManager.resolvePosition(it, cw, ch, w, h);
                out.push(Qt.rect(
                    Math.max(0, Math.round(pos.x - pad)),
                    Math.max(0, Math.round(pos.y - pad)),
                    Math.round(w + pad * 2),
                    Math.round(h + pad * 2)
                ));
            }
            return out;
        }

        function rectFor(idx) {
            const arr = canvasWin.widgetRects;
            return (idx >= 0 && idx < arr.length) ? arr[idx] : canvasWin._emptyRect;
        }

        readonly property bool fullMask: DesktopWidgetManager.editMode || DesktopWidgetManager.wantKeyboardFocus || canvasWin.anyDragging

        // Persistent non-empty 1x1 corner mask prevents Quickshell from toggling
        // Qt::WindowTransparentForInput (0x0 -> non-empty) which triggers a QtWayland
        // window destroy/recreate cycle that can lose the Bottom layer on KWin.
        mask: Region {
            Region {
                x: 0; y: 0
                width: canvasWin.fullMask ? Math.max(1, canvasWin.width) : 1
                height: canvasWin.fullMask ? Math.max(1, canvasWin.height) : 1
            }
            Region { x: canvasWin.rectFor(0).x;  y: canvasWin.rectFor(0).y;  width: canvasWin.rectFor(0).width;  height: canvasWin.rectFor(0).height }
            Region { x: canvasWin.rectFor(1).x;  y: canvasWin.rectFor(1).y;  width: canvasWin.rectFor(1).width;  height: canvasWin.rectFor(1).height }
            Region { x: canvasWin.rectFor(2).x;  y: canvasWin.rectFor(2).y;  width: canvasWin.rectFor(2).width;  height: canvasWin.rectFor(2).height }
            Region { x: canvasWin.rectFor(3).x;  y: canvasWin.rectFor(3).y;  width: canvasWin.rectFor(3).width;  height: canvasWin.rectFor(3).height }
            Region { x: canvasWin.rectFor(4).x;  y: canvasWin.rectFor(4).y;  width: canvasWin.rectFor(4).width;  height: canvasWin.rectFor(4).height }
            Region { x: canvasWin.rectFor(5).x;  y: canvasWin.rectFor(5).y;  width: canvasWin.rectFor(5).width;  height: canvasWin.rectFor(5).height }
            Region { x: canvasWin.rectFor(6).x;  y: canvasWin.rectFor(6).y;  width: canvasWin.rectFor(6).width;  height: canvasWin.rectFor(6).height }
            Region { x: canvasWin.rectFor(7).x;  y: canvasWin.rectFor(7).y;  width: canvasWin.rectFor(7).width;  height: canvasWin.rectFor(7).height }
            Region { x: canvasWin.rectFor(8).x;  y: canvasWin.rectFor(8).y;  width: canvasWin.rectFor(8).width;  height: canvasWin.rectFor(8).height }
            Region { x: canvasWin.rectFor(9).x;  y: canvasWin.rectFor(9).y;  width: canvasWin.rectFor(9).width;  height: canvasWin.rectFor(9).height }
            Region { x: canvasWin.rectFor(10).x; y: canvasWin.rectFor(10).y; width: canvasWin.rectFor(10).width; height: canvasWin.rectFor(10).height }
            Region { x: canvasWin.rectFor(11).x; y: canvasWin.rectFor(11).y; width: canvasWin.rectFor(11).width; height: canvasWin.rectFor(11).height }
            Region { x: canvasWin.rectFor(12).x; y: canvasWin.rectFor(12).y; width: canvasWin.rectFor(12).width; height: canvasWin.rectFor(12).height }
            Region { x: canvasWin.rectFor(13).x; y: canvasWin.rectFor(13).y; width: canvasWin.rectFor(13).width; height: canvasWin.rectFor(13).height }
            Region { x: canvasWin.rectFor(14).x; y: canvasWin.rectFor(14).y; width: canvasWin.rectFor(14).width; height: canvasWin.rectFor(14).height }
            Region { x: canvasWin.rectFor(15).x; y: canvasWin.rectFor(15).y; width: canvasWin.rectFor(15).width; height: canvasWin.rectFor(15).height }
            Region { x: canvasWin.rectFor(16).x; y: canvasWin.rectFor(16).y; width: canvasWin.rectFor(16).width; height: canvasWin.rectFor(16).height }
            Region { x: canvasWin.rectFor(17).x; y: canvasWin.rectFor(17).y; width: canvasWin.rectFor(17).width; height: canvasWin.rectFor(17).height }
            Region { x: canvasWin.rectFor(18).x; y: canvasWin.rectFor(18).y; width: canvasWin.rectFor(18).width; height: canvasWin.rectFor(18).height }
            Region { x: canvasWin.rectFor(19).x; y: canvasWin.rectFor(19).y; width: canvasWin.rectFor(19).width; height: canvasWin.rectFor(19).height }
            Region { x: canvasWin.rectFor(20).x; y: canvasWin.rectFor(20).y; width: canvasWin.rectFor(20).width; height: canvasWin.rectFor(20).height }
            Region { x: canvasWin.rectFor(21).x; y: canvasWin.rectFor(21).y; width: canvasWin.rectFor(21).width; height: canvasWin.rectFor(21).height }
            Region { x: canvasWin.rectFor(22).x; y: canvasWin.rectFor(22).y; width: canvasWin.rectFor(22).width; height: canvasWin.rectFor(22).height }
            Region { x: canvasWin.rectFor(23).x; y: canvasWin.rectFor(23).y; width: canvasWin.rectFor(23).width; height: canvasWin.rectFor(23).height }
            Region { x: canvasWin.rectFor(24).x; y: canvasWin.rectFor(24).y; width: canvasWin.rectFor(24).width; height: canvasWin.rectFor(24).height }
            Region { x: canvasWin.rectFor(25).x; y: canvasWin.rectFor(25).y; width: canvasWin.rectFor(25).width; height: canvasWin.rectFor(25).height }
            Region { x: canvasWin.rectFor(26).x; y: canvasWin.rectFor(26).y; width: canvasWin.rectFor(26).width; height: canvasWin.rectFor(26).height }
            Region { x: canvasWin.rectFor(27).x; y: canvasWin.rectFor(27).y; width: canvasWin.rectFor(27).width; height: canvasWin.rectFor(27).height }
            Region { x: canvasWin.rectFor(28).x; y: canvasWin.rectFor(28).y; width: canvasWin.rectFor(28).width; height: canvasWin.rectFor(28).height }
            Region { x: canvasWin.rectFor(29).x; y: canvasWin.rectFor(29).y; width: canvasWin.rectFor(29).width; height: canvasWin.rectFor(29).height }
            Region { x: canvasWin.rectFor(30).x; y: canvasWin.rectFor(30).y; width: canvasWin.rectFor(30).width; height: canvasWin.rectFor(30).height }
            Region { x: canvasWin.rectFor(31).x; y: canvasWin.rectFor(31).y; width: canvasWin.rectFor(31).width; height: canvasWin.rectFor(31).height }
            Region { x: canvasWin.rectFor(32).x; y: canvasWin.rectFor(32).y; width: canvasWin.rectFor(32).width; height: canvasWin.rectFor(32).height }
            Region { x: canvasWin.rectFor(33).x; y: canvasWin.rectFor(33).y; width: canvasWin.rectFor(33).width; height: canvasWin.rectFor(33).height }
            Region { x: canvasWin.rectFor(34).x; y: canvasWin.rectFor(34).y; width: canvasWin.rectFor(34).width; height: canvasWin.rectFor(34).height }
            Region { x: canvasWin.rectFor(35).x; y: canvasWin.rectFor(35).y; width: canvasWin.rectFor(35).width; height: canvasWin.rectFor(35).height }
        }

        // Click blank desktop during edit mode or text input -> exit edit / release keyboard focus
        MouseArea {
            anchors.fill: parent
            enabled: DesktopWidgetManager.editMode || DesktopWidgetManager.wantKeyboardFocus
            onClicked: {
                DesktopWidgetManager.editMode = false;
                DesktopWidgetManager.setKeyboardFocus(false);
            }
        }

        Item {
            id: canvasRoot
            anchors.fill: parent

            Repeater {
                model: canvasWin.screenInstances

                DesktopWidgetCard {
                    required property var modelData
                    instanceData: modelData
                    screenName: canvasWin.screenName
                    canvasWidth: canvasRoot.width
                    canvasHeight: canvasRoot.height
                    onDragStarted: canvasWin.anyDragging = true
                    onDragFinished: canvasWin.anyDragging = false
                }
            }
        }

        // Floating top-center banner when Edit Mode is active
        Rectangle {
            visible: DesktopWidgetManager.editMode
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.topMargin: 20
            width: editRow.implicitWidth + 28
            height: 44
            radius: 22
            color: ThemeState.m3primaryContainer
            z: 200

            Row {
                id: editRow
                anchors.centerIn: parent
                spacing: 12

                Md3Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "open_with"
                    size: 18
                    color: ThemeState.m3onPrimaryContainer
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "拖动小组件调整位置 · 自动吸附网格"
                    font.family: ThemeState.uiFont
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: ThemeState.m3onPrimaryContainer
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: doneTxt.implicitWidth + 20
                    height: 28
                    radius: 14
                    color: ThemeState.m3primary

                    Text {
                        id: doneTxt
                        anchors.centerIn: parent
                        text: "完成"
                        font.family: ThemeState.uiFont
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        color: ThemeState.m3onPrimary
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: DesktopWidgetManager.editMode = false
                    }
                }
            }
        }
    }
}
