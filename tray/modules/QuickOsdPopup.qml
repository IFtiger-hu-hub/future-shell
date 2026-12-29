import QtQuick
import QtQuick.Layouts
import "../theme"
import "../services"
import "../components"

// Compact liquid-bridged OSD panel hosted inside PopupOverlay (Md3CellSplitHost)
// when scrolling the mouse wheel over the TrayBar volume or brightness icon.
Item {
    id: osdPopup

    required property var screen
    required property string screenName
    property string mode: "sound" // "sound" | "brightness"
    property bool isOpen: false
    property bool hostSettled: false

    readonly property real preferredWidth: ThemeState.sc(276)
    readonly property real preferredHeight: slider.implicitHeight + ThemeState.sc(20)
    readonly property int preferredCornerRadius: ThemeState.sc(24)
    readonly property int preferredEdgeOffset: ThemeState.sc(16)

    onIsOpenChanged: {
        if (!isOpen && ThemeState.osdPopupHovered)
            ThemeState.osdPopupHovered = false;
    }

    HoverHandler {
        id: osdHover
        enabled: osdPopup.isOpen
        onHoveredChanged: ThemeState.osdPopupHovered = osdPopup.isOpen && hovered
    }

    Component.onDestruction: {
        if (ThemeState.osdPopupHovered)
            ThemeState.osdPopupHovered = false;
    }

    Md3Slider {
        id: slider
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: ThemeState.sc(10)
        icon: osdPopup.mode === "brightness"
            ? (ThemeState.nightLight ? "bedtime" : "light_mode")
            : SystemServices.volumeIcon
        label: osdPopup.mode === "brightness" ? "屏幕亮度" : "主音量"
        value: osdPopup.mode === "brightness"
            ? SystemServices.screenBrightnessRatio(osdPopup.screen)
            : (SystemServices.muted ? 0.0 : Math.min(1.0, SystemServices.volume))
        iconClickable: osdPopup.mode === "sound"
        onIconClicked: {
            if (osdPopup.mode === "sound")
                SystemServices.toggleMute();
        }
        onMoved: v => {
            if (osdPopup.mode === "brightness")
                SystemServices.setScreenBrightness(osdPopup.screen, v);
            else
                SystemServices.setVolume(v);
            ThemeState.bumpOsdAutoClose();
        }
    }
}
