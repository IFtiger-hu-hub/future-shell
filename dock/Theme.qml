pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "../tray/theme"

Singleton {
    id: root

    property bool systemLight: false
    property color kdeAccent: "#9270e4"
    property bool md3Light: true
    property bool md3Glass: true
    property color md3Seed: "#1A73E8"

    function _hexToHsl(hex) {
        const clean = String(hex || "#1A73E8").replace("#", "");
        const r = parseInt(clean.slice(0, 2), 16) / 255;
        const g = parseInt(clean.slice(2, 4), 16) / 255;
        const b = parseInt(clean.slice(4, 6), 16) / 255;
        const max = Math.max(r, g, b);
        const min = Math.min(r, g, b);
        let h = 0;
        let s = 0;
        const l = (max + min) / 2;
        if (max !== min) {
            const d = max - min;
            s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
            if (max === r)
                h = (g - b) / d + (g < b ? 6 : 0);
            else if (max === g)
                h = (b - r) / d + 2;
            else
                h = (r - g) / d + 4;
            h /= 6;
        }
        return { h: h * 360, s: s * 100, l: l * 100 };
    }

    function _hslColor(h, s, l, alpha) {
        const hh = ((h % 360) + 360) % 360;
        const ss = Math.max(0, Math.min(100, s)) / 100;
        const ll = Math.max(0, Math.min(100, l)) / 100;
        const c = (1 - Math.abs(2 * ll - 1)) * ss;
        const x = c * (1 - Math.abs(((hh / 60) % 2) - 1));
        const m = ll - c / 2;
        let r = 0, g = 0, b = 0;
        if (hh < 60) { r = c; g = x; }
        else if (hh < 120) { r = x; g = c; }
        else if (hh < 180) { g = c; b = x; }
        else if (hh < 240) { g = x; b = c; }
        else if (hh < 300) { r = x; b = c; }
        else { r = c; b = x; }
        return Qt.rgba(r + m, g + m, b + m, alpha === undefined ? 1.0 : alpha);
    }

    readonly property var _md3Hsl: _hexToHsl(md3Seed)
    readonly property real _h: _md3Hsl.h
    readonly property real _sat: Math.max(32, Math.min(_md3Hsl.s, 82))
    readonly property real _nSat: Math.min(20, Math.max(10, _sat * 0.22))

    // Exact live bindings to ThemeState so Dock and TrayBar share 100% identical M3 Expressive Tonal surfaces
    readonly property color m3surfaceLowest: ThemeState.m3surfaceLowest
    readonly property color m3surface: ThemeState.m3surface
    readonly property color m3surfaceLow: ThemeState.m3surfaceLow
    readonly property color m3surfaceContainer: ThemeState.m3surfaceContainer
    readonly property color m3surfaceHigh: ThemeState.m3surfaceHigh
    readonly property color m3surfaceHighest: ThemeState.m3surfaceHighest
    readonly property color m3primary: ThemeState.m3primary
    readonly property color m3onPrimary: ThemeState.m3onPrimary
    readonly property color m3primaryContainer: ThemeState.m3primaryContainer
    readonly property color m3onPrimaryContainer: ThemeState.m3onPrimaryContainer
    readonly property color m3secondary: ThemeState.m3secondary
    readonly property color m3onSecondary: ThemeState.m3onSecondary
    readonly property color m3secondaryContainer: ThemeState.m3secondaryContainer
    readonly property color m3onSecondaryContainer: ThemeState.m3onSecondaryContainer
    readonly property color m3tertiary: ThemeState.m3tertiary
    readonly property color m3onTertiary: ThemeState.m3onTertiary
    readonly property color m3tertiaryContainer: ThemeState.m3tertiaryContainer
    readonly property color m3onTertiaryContainer: ThemeState.m3onTertiaryContainer
    readonly property color m3error: ThemeState.m3error
    readonly property color m3errorContainer: ThemeState.m3errorContainer
    readonly property color m3onErrorContainer: ThemeState.m3onErrorContainer
    readonly property color m3onSurface: ThemeState.m3onSurface
    readonly property color m3onSurfaceVariant: ThemeState.m3onSurfaceVariant
    readonly property color m3outlineVariant: ThemeState.m3outlineVariant
    readonly property color md3PlateSurface: ThemeState.m3surfaceContainer
    readonly property color md3PopupSurface: ThemeState.m3surfaceContainer
    readonly property color md3EdgeBorder: ThemeState.m3outlineVariant
    readonly property color md3ActiveTile: m3secondaryContainer
    readonly property color md3RunningTile: m3surfaceHighest
    readonly property color md3HoverTile: m3primaryContainer
    readonly property color md3TileBorder: m3primary
    readonly property color accent: m3primary

    function applyMd3State(raw) {
        if (!raw || !raw.trim())
            return;
        try {
            const data = JSON.parse(raw);
            if (data.mode === "dark")
                root.md3Light = false;
            else if (data.mode === "light")
                root.md3Light = true;
            if (data.surfaceStyle === "tonal")
                root.md3Glass = false;
            else if (data.surfaceStyle === "glass")
                root.md3Glass = true;
            if (data.seedHex)
                root.md3Seed = data.seedHex;
        } catch (e) {}
    }

    // Unified Material 3 Expressive Tonal surfaces (zero glass blur / wireframe clutter)
    readonly property bool isLight: ThemeState.isLight
    readonly property bool solidTheme: true
    readonly property bool useBlur: false
    readonly property real glassAlpha: 1.0

    function tintAlpha(c, mult) {
        return Qt.rgba(c.r, c.g, c.b, Math.max(0, Math.min(1, c.a * mult)));
    }

    readonly property bool glassLight: ThemeState.isLight

    readonly property color glassTop: m3surfaceContainer
    readonly property color glassBottom: m3surfaceContainer
    readonly property color glassBorder: m3outlineVariant
    readonly property color sheen: "transparent"
    readonly property color shade: "transparent"
    readonly property color separator: Qt.rgba(m3outlineVariant.r, m3outlineVariant.g, m3outlineVariant.b, 0.75)
    readonly property color dot: Qt.rgba(m3primary.r, m3primary.g, m3primary.b, isLight ? 0.52 : 0.65)
    readonly property color dotActive: m3primary
    readonly property color text: m3onSurface
    readonly property color textMuted: m3onSurfaceVariant
    readonly property color track: m3surfaceHighest
    readonly property color shadow: ThemeState.shadowColor
    readonly property color knob: m3onPrimary
    readonly property string uiFont: ThemeState.uiFont
    readonly property string symbolFont: ThemeState.iconFont

    // Popover surface & interactive tokens (pure M3 Expressive tonal hierarchy)
    readonly property color popoverTop: m3surfaceContainer
    readonly property color popoverBottom: m3surfaceContainer
    readonly property color popoverBorder: m3outlineVariant
    readonly property color popoverInnerRim: "transparent"
    readonly property color popoverSpecular: "transparent"
    readonly property color hairline: Qt.rgba(m3outlineVariant.r, m3outlineVariant.g, m3outlineVariant.b, 0.55)
    readonly property color cardBg: ThemeState.tileBg
    readonly property color cardBorder: "transparent"
    readonly property color cardHover: ThemeState.tileHoverBg
    readonly property color cardHoverBorder: "transparent"
    readonly property color wellInCard: ThemeState.wellInCardBg
    readonly property color pillBg: ThemeState.wellBg
    readonly property color pillHover: ThemeState.tileHoverBg
    readonly property color groupTile: m3secondaryContainer
    readonly property color groupTileBorder: m3primary
    readonly property color runningZoneBg: Qt.rgba(m3secondaryContainer.r, m3secondaryContainer.g, m3secondaryContainer.b, 0.85)
    readonly property color runningZoneBorder: Qt.rgba(m3primary.r, m3primary.g, m3primary.b, 0.24)
    readonly property color pillBorder: "transparent"
    readonly property color danger: m3error
    readonly property color dangerTint: m3errorContainer
    readonly property color dangerBorder: Qt.rgba(m3error.r, m3error.g, m3error.b, 0.35)

    function parseColor(value) {
        if (!value)
            return null;
        const s = String(value).trim();
        if (s.startsWith("#"))
            return s;
        const parts = s.split(",").map(x => parseInt(x, 10));
        if (parts.length < 3 || parts.some(n => isNaN(n)))
            return null;
        return Qt.rgba(parts[0] / 255, parts[1] / 255, parts[2] / 255, 1);
    }

    function apply(groups) {
        const general = groups["[General]"] || ({});
        const accent = root.parseColor(general["AccentColor"])
            || root.parseColor((groups["[Colors:Selection]"] || ({}))["BackgroundNormal"]);
        if (accent)
            root.kdeAccent = accent;

        const windowBg = root.parseColor((groups["[Colors:Window]"] || ({}))["BackgroundNormal"]);
        if (windowBg) {
            const y = 0.2126 * windowBg.r + 0.7152 * windowBg.g + 0.0722 * windowBg.b;
            root.systemLight = y > 0.55;
        }
    }

    function syncFromThemeState() {
        root.md3Light = ThemeState.mode !== "dark";
        root.md3Glass = ThemeState.surfaceStyle !== "tonal";
        if (ThemeState.seedHex)
            root.md3Seed = ThemeState.seedHex;
    }

    Component.onCompleted: syncFromThemeState()

    Connections {
        target: ThemeState
        function onModeChanged() { root.syncFromThemeState(); }
        function onSurfaceStyleChanged() { root.syncFromThemeState(); }
        function onSeedHexChanged() { root.syncFromThemeState(); }
    }

    FileView {
        path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/kdeglobals"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.apply(Ini.parse(text()))
    }
}
