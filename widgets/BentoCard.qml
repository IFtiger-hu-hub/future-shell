import QtQuick
import "../tray/theme"

// Tactile Bento Base Card Surface (Sapientaste-inspired crisp white/ink card with hairline border).
Rectangle {
    id: root
    property int widgetCols: 2
    property int widgetRows: 2
    property bool previewMode: false

    // Read by DesktopWidgetCard so shadow & edit-mode outline hug the 22px Bento corner cleanly
    readonly property int cardRadius: 22
    readonly property bool isLight: ThemeState.isLight

    // Unified Tactile Bento semantic palette (adapts automatically between Light & Dark desktop themes)
    readonly property color surfaceColor: isLight ? "#FFFFFF" : "#181A1E"
    readonly property color subtleBg: isLight ? "#F3F4F6" : "#24272E"
    readonly property color subtleHoverBg: isLight ? "#E8EAEE" : "#2E323B"
    readonly property color borderColor: isLight ? "#E5E7EB" : "#2B2F37"
    readonly property color inkColor: isLight ? "#111315" : "#F5F6F8"
    readonly property color mutedColor: isLight ? "#6E7480" : "#98A0AE"
    readonly property color faintColor: isLight ? "#A1A7B3" : "#646C7A"

    readonly property color accentBlue: "#2F88FF"
    readonly property color accentBlueSoft: isLight ? "#EAF3FF" : "#1B2C45"
    readonly property color accentGreen: "#1FC157"
    readonly property color accentGreenSoft: isLight ? "#E7FAEE" : "#162E20"
    readonly property color accentYellow: "#FACC15"
    readonly property color accentYellowSoft: isLight ? "#FEF9C3" : "#352F14"
    readonly property color accentRed: "#EF4444"
    readonly property color accentRedSoft: isLight ? "#FEE2E2" : "#361B1B"
    readonly property color accentOrange: "#F97316"

    radius: cardRadius
    color: surfaceColor
    border.width: 1
    border.color: borderColor
}
