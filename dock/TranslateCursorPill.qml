import Quickshell
import Quickshell.Wayland
import QtQuick

// Floating Wayland capsule shown when a new Primary Selection is captured and Translate widget is enabled.
PanelWindow {
    id: win

    readonly property bool widgetEnabled: Config.widgetOn("Translate")
    readonly property bool shouldShow: widgetEnabled && TranslateService.hasPendingSelection && TranslateService.selectionText !== "" && !TranslateService.loading

    screen: {
        const list = Quickshell.screens || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].name === DockBus.activeLauncherScreen)
                return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }

    visible: shouldShow
    anchors {
        top: true
        right: true
    }
    margins {
        top: 56
        right: 24
    }
    implicitWidth: pill.width + 8
    implicitHeight: pill.height + 8
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "future-translate-pill"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Timer {
        id: autoHideTimer
        interval: 6000
        repeat: false
        onTriggered: TranslateService.hasPendingSelection = false
    }

    onShouldShowChanged: {
        if (shouldShow)
            autoHideTimer.restart();
        else
            autoHideTimer.stop();
    }

    Rectangle {
        id: pill
        anchors.centerIn: parent
        width: row.implicitWidth + 20
        height: 36
        radius: 18
        color: Theme.popoverTop
        border.width: 1
        border.color: Theme.popoverBorder
        opacity: win.shouldShow ? 1.0 : 0.0
        scale: win.shouldShow ? 1.0 : 0.90

        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 7

            Rectangle {
                width: 24
                height: 24
                radius: 12
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.accent

                Text {
                    anchors.centerIn: parent
                    text: "translate"
                    font.family: Theme.symbolFont
                    font.pixelSize: 14
                    color: "#FFFFFF"
                    font.hintingPreference: Font.PreferNoHinting
                    renderType: Text.QtRendering
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "翻译选区"
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 12
                font.weight: Font.DemiBold
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }

            Rectangle {
                width: 20
                height: 20
                radius: 10
                anchors.verticalCenter: parent.verticalCenter
                color: closeHover.hovered ? Theme.pillHover : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "close"
                    font.family: Theme.symbolFont
                    font.pixelSize: 14
                    color: Theme.textMuted
                    font.hintingPreference: Font.PreferNoHinting
                    renderType: Text.QtRendering
                }

                HoverHandler { id: closeHover; cursorShape: Qt.PointingHandCursor }
                MouseArea {
                    anchors.fill: parent
                    onClicked: TranslateService.hasPendingSelection = false
                }
            }
        }

        MouseArea {
            z: -1
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                TranslateService.translateSelection();
                DockBus.pendingArg = "Translate";
                DockBus.request("widget");
            }
        }
    }
}
