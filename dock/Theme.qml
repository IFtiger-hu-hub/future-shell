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

    // Bit-for-bit parity with md3-shell/theme/ThemeState.qml
    readonly property color m3surfaceContainer: md3Light ? _hslColor(_h, _nSat + 6, 94.0) : _hslColor(_h, _nSat, 14.2)
    readonly property color m3surfaceHigh: md3Light ? _hslColor(_h, _nSat + 8, 91.0) : _hslColor(_h, _nSat, 18.0)
    readonly property color m3surfaceHighest: md3Light ? _hslColor(_h, _nSat + 8, 87.5) : _hslColor(_h, _nSat, 23.5)
    readonly property color m3primary: md3Light ? _hslColor(_h, _sat, 44) : _hslColor(_h, Math.min(_sat + 10, 88), 79)
    readonly property color m3onPrimary: md3Light ? "#ffffff" : _hslColor(_h, _sat, 17)
    readonly property color m3primaryContainer: md3Light ? _hslColor(_h, Math.min(_sat + 14, 92), 89) : _hslColor(_h, Math.max(_sat - 6, 30), 31)
    readonly property color m3onPrimaryContainer: md3Light ? _hslColor(_h, _sat, 15) : _hslColor(_h, 82, 92)
    readonly property color m3secondaryContainer: md3Light ? _hslColor(_h + 14, Math.min(_nSat + 22, 46), 90) : _hslColor(_h + 16, Math.max(_nSat + 12, 24), 25)
    readonly property color m3onSecondaryContainer: md3Light ? _hslColor(_h + 14, 38, 19) : _hslColor(_h + 16, 48, 90)
    readonly property color m3onSurface: md3Light ? _hslColor(_h, 16, 12) : _hslColor(_h, 10, 92)
    readonly property color m3onSurfaceVariant: md3Light ? _hslColor(_h, 12, 34) : _hslColor(_h, 12, 76)
    readonly property color m3outlineVariant: md3Light
        ? _hslColor(_h, _nSat + 4, 82, md3Glass ? 0.55 : 0.92)
        : _hslColor(_h, _nSat, 31, md3Glass ? 0.55 : 0.92)
    readonly property color md3PlateSurface: md3Glass
        ? (md3Light ? _hslColor(_h, _nSat + 10, 96.5, 0.78) : _hslColor(_h, _nSat + 4, 13.5, 0.76))
        : m3surfaceContainer
    readonly property color md3PopupSurface: md3Glass
        ? (md3Light ? _hslColor(_h, _nSat + 8, 97.2, 0.84) : _hslColor(_h, _nSat + 4, 14.5, 0.84))
        : m3surfaceContainer
    readonly property color md3EdgeBorder: md3Glass
        ? (md3Light ? Qt.rgba(1, 1, 1, 0.90) : Qt.rgba(1, 1, 1, 0.18))
        : m3outlineVariant
    readonly property color md3ActiveTile: m3secondaryContainer
    readonly property color md3RunningTile: m3surfaceHighest
    readonly property color md3HoverTile: m3primaryContainer
    readonly property color md3TileBorder: m3primary
    readonly property color accent: Config.theme === "md3" ? m3primary : kdeAccent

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

    readonly property bool isLight: {
        if (Config.appearance === "light")
            return true;
        if (Config.appearance === "dark")
            return false;
        return root.systemLight;
    }

    readonly property bool solidTheme: Config.theme === "white" || Config.theme === "black" || (Config.theme === "md3" && !md3Glass)
    readonly property bool useBlur: !solidTheme
    readonly property real glassAlpha: solidTheme ? 1.0 : Math.max(0.55, Math.min(1.0, Config.glassOpacity))

    function tintAlpha(c, mult) {
        return Qt.rgba(c.r, c.g, c.b, Math.max(0, Math.min(1, c.a * mult)));
    }

    // Frost/white are always light plates, ink/black always dark ones. md3 follows md3-shell state.
    readonly property bool glassLight: Config.theme === "md3"
        ? md3Light
        : ((Config.theme === "frost" || Config.theme === "white")
            ? true
            : ((Config.theme === "ink" || Config.theme === "black") ? false : isLight))

    readonly property color glassTop: {
        switch (Config.theme) {
        case "white":
            return "#ffffff";
        case "black":
            return "#000000";
        case "graphite":
            return tintAlpha(glassLight ? Qt.rgba(0.86, 0.87, 0.90, 0.76) : Qt.rgba(0.40, 0.41, 0.44, 0.72), glassAlpha);
        case "frost":
            return tintAlpha(Qt.rgba(1, 1, 1, 0.80), glassAlpha);
        case "ink":
            return tintAlpha(Qt.rgba(0.11, 0.11, 0.13, 0.88), glassAlpha);
        case "accent":
            return tintAlpha(Qt.rgba(accent.r, accent.g, accent.b, glassLight ? 0.38 : 0.55), glassAlpha);
        case "md3":
            if (!md3Glass)
                return m3surfaceContainer;
            return tintAlpha(md3PlateSurface, glassAlpha);
        default:
            return tintAlpha(glassLight ? Qt.rgba(1, 1, 1, 0.70) : Qt.rgba(0.30, 0.30, 0.33, 0.62), glassAlpha);
        }
    }
    readonly property color glassBottom: {
        switch (Config.theme) {
        case "white":
            return "#ffffff";
        case "black":
            return "#000000";
        case "graphite":
            return tintAlpha(glassLight ? Qt.rgba(0.74, 0.75, 0.78, 0.62) : Qt.rgba(0.14, 0.14, 0.16, 0.70), glassAlpha);
        case "frost":
            return tintAlpha(Qt.rgba(0.84, 0.89, 0.96, 0.62), glassAlpha);
        case "ink":
            return tintAlpha(Qt.rgba(0.02, 0.02, 0.03, 0.82), glassAlpha);
        case "accent":
            return tintAlpha(glassLight
                    ? Qt.rgba(0.55 + accent.r * 0.45, 0.55 + accent.g * 0.45, 0.55 + accent.b * 0.45, 0.50)
                    : Qt.rgba(accent.r * 0.28, accent.g * 0.28, accent.b * 0.28, 0.74), glassAlpha);
        case "md3":
            if (!md3Glass)
                return m3surfaceContainer;
            return tintAlpha(md3PlateSurface, glassAlpha);
        default:
            return tintAlpha(glassLight ? Qt.rgba(0.93, 0.93, 0.95, 0.52) : Qt.rgba(0.08, 0.08, 0.10, 0.58), glassAlpha);
        }
    }
    readonly property color glassBorder: {
        if (Config.theme === "white")
            return Qt.rgba(0, 0, 0, 0.12);
        if (Config.theme === "black")
            return Qt.rgba(1, 1, 1, 0.14);
        if (Config.theme === "ink")
            return Qt.rgba(1, 1, 1, 0.14);
        if (Config.theme === "accent")
            return Qt.rgba(1, 1, 1, glassLight ? 0.55 : 0.22);
        if (Config.theme === "md3")
            return md3EdgeBorder;
        return glassLight ? Qt.rgba(1, 1, 1, 0.82) : Qt.rgba(1, 1, 1, 0.18);
    }
    readonly property color sheen: solidTheme ? "transparent" : (glassLight ? Qt.rgba(1, 1, 1, Config.theme === "frost" ? 0.70 : 0.55) : Qt.rgba(1, 1, 1, Config.theme === "ink" ? 0.07 : 0.12))
    readonly property color shade: solidTheme ? "transparent" : (glassLight ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(0, 0, 0, Config.theme === "ink" ? 0.35 : 0.22))
    readonly property color separator: glassLight ? Qt.rgba(0, 0, 0, 0.16) : Qt.rgba(1, 1, 1, 0.20)
    readonly property color dot: Config.theme === "md3"
        ? Qt.rgba(m3primary.r, m3primary.g, m3primary.b, md3Light ? 0.52 : 0.62)
        : (glassLight ? Qt.rgba(0, 0, 0, 0.42) : Qt.rgba(1, 1, 1, 0.72))
    readonly property color dotActive: Config.theme === "md3"
        ? m3primary
        : (glassLight ? Qt.rgba(0, 0, 0, 0.82) : Qt.rgba(1, 1, 1, 0.98))
    readonly property color text: Config.theme === "md3" ? m3onSurface : (glassLight ? Qt.rgba(0, 0, 0, 0.86) : Qt.rgba(1, 1, 1, 0.92))
    readonly property color textMuted: Config.theme === "md3" ? m3onSurfaceVariant : (glassLight ? Qt.rgba(0, 0, 0, 0.46) : Qt.rgba(1, 1, 1, 0.52))
    readonly property color track: glassLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.12)
    readonly property color shadow: glassLight ? Qt.rgba(0, 0, 0, 0.18) : Qt.rgba(0, 0, 0, 0.48)
    readonly property color knob: Qt.rgba(1, 1, 1, 0.98)
    readonly property string uiFont: "Noto Sans"

    // Popover surface & interactive tokens
    readonly property color popoverTop: {
        if (Config.theme === "white")
            return "#ffffff";
        if (Config.theme === "black")
            return "#000000";
        const popScale = 0.72 + 0.28 * glassAlpha;
        if (glassLight) {
            if (Config.theme === "md3")
                return md3Glass ? tintAlpha(md3PopupSurface, popScale) : m3surfaceContainer;
            if (Config.theme === "accent")
                return tintAlpha(Qt.rgba(0.95 + accent.r * 0.04, 0.95 + accent.g * 0.04, 0.96 + accent.b * 0.04, 0.90), popScale);
            return tintAlpha(Qt.rgba(0.975, 0.98, 0.992, 0.90), popScale);
        }
        if (Config.theme === "md3")
            return md3Glass ? tintAlpha(md3PopupSurface, popScale) : m3surfaceContainer;
        if (Config.theme === "ink")
            return tintAlpha(Qt.rgba(0.085, 0.09, 0.11, 0.93), popScale);
        if (Config.theme === "accent")
            return tintAlpha(Qt.rgba(0.10 + accent.r * 0.10, 0.105 + accent.g * 0.10, 0.125 + accent.b * 0.12, 0.90), popScale);
        return tintAlpha(Qt.rgba(0.12, 0.13, 0.155, 0.88), popScale);
    }
    readonly property color popoverBottom: {
        if (Config.theme === "white")
            return "#ffffff";
        if (Config.theme === "black")
            return "#000000";
        const popScale = 0.72 + 0.28 * glassAlpha;
        if (glassLight) {
            if (Config.theme === "md3")
                return md3Glass ? tintAlpha(md3PopupSurface, popScale) : m3surfaceContainer;
            if (Config.theme === "accent")
                return tintAlpha(Qt.rgba(0.90 + accent.r * 0.05, 0.90 + accent.g * 0.05, 0.92 + accent.b * 0.05, 0.85), popScale);
            return tintAlpha(Qt.rgba(0.925, 0.935, 0.958, 0.85), popScale);
        }
        if (Config.theme === "md3")
            return md3Glass ? tintAlpha(md3PopupSurface, popScale) : m3surfaceContainer;
        if (Config.theme === "ink")
            return tintAlpha(Qt.rgba(0.04, 0.045, 0.06, 0.95), popScale);
        if (Config.theme === "accent")
            return tintAlpha(Qt.rgba(0.055 + accent.r * 0.07, 0.06 + accent.g * 0.07, 0.08 + accent.b * 0.09, 0.93), popScale);
        return tintAlpha(Qt.rgba(0.068, 0.074, 0.092, 0.92), popScale);
    }
    readonly property color popoverBorder: {
        if (Config.theme === "md3")
            return md3EdgeBorder;
        if (Config.theme === "white")
            return Qt.rgba(0, 0, 0, 0.12);
        if (Config.theme === "black")
            return Qt.rgba(1, 1, 1, 0.16);
        return glassLight ? Qt.rgba(0, 0, 0, 0.11) : Qt.rgba(1, 1, 1, 0.14);
    }
    readonly property color popoverInnerRim: solidTheme ? "transparent" : (glassLight ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(1, 1, 1, 0.06))
    readonly property color popoverSpecular: solidTheme ? "transparent" : (glassLight ? Qt.rgba(1, 1, 1, 0.92) : Qt.rgba(1, 1, 1, 0.24))
    readonly property color hairline: Config.theme === "md3"
        ? Qt.rgba(m3outlineVariant.r, m3outlineVariant.g, m3outlineVariant.b, 0.55)
        : (Config.theme === "black" ? Qt.rgba(1, 1, 1, 0.12) : (glassLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.09)))
    readonly property color cardBg: Config.theme === "md3"
        ? Qt.rgba(m3surfaceHighest.r, m3surfaceHighest.g, m3surfaceHighest.b, md3Glass ? 0.56 : 0.72)
        : (Config.theme === "black" ? Qt.rgba(1, 1, 1, 0.06) : (glassLight ? Qt.rgba(0, 0, 0, 0.032) : Qt.rgba(1, 1, 1, 0.042)))
    readonly property color cardBorder: Config.theme === "md3"
        ? Qt.rgba(m3outlineVariant.r, m3outlineVariant.g, m3outlineVariant.b, 0.45)
        : (Config.theme === "black" ? Qt.rgba(1, 1, 1, 0.11) : (glassLight ? Qt.rgba(0, 0, 0, 0.068) : Qt.rgba(1, 1, 1, 0.08)))
    readonly property color cardHover: Config.theme === "md3"
        ? Qt.rgba(m3secondaryContainer.r, m3secondaryContainer.g, m3secondaryContainer.b, 0.78)
        : (Config.theme === "black" ? Qt.rgba(1, 1, 1, 0.11) : (glassLight ? Qt.rgba(0, 0, 0, 0.065) : Qt.rgba(1, 1, 1, 0.095)))
    readonly property color cardHoverBorder: Config.theme === "md3"
        ? Qt.rgba(m3primary.r, m3primary.g, m3primary.b, 0.45)
        : (glassLight ? Qt.rgba(0, 0, 0, 0.13) : Qt.rgba(1, 1, 1, 0.17))
    readonly property color pillBg: Config.theme === "md3"
        ? Qt.rgba(m3surfaceHigh.r, m3surfaceHigh.g, m3surfaceHigh.b, 0.85)
        : (Config.theme === "black" ? Qt.rgba(1, 1, 1, 0.09) : (glassLight ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(1, 1, 1, 0.07)))
    readonly property color pillHover: Config.theme === "md3"
        ? m3secondaryContainer
        : (glassLight ? Qt.rgba(0, 0, 0, 0.095) : Qt.rgba(1, 1, 1, 0.13))
    // App group tile on the dock plate: a recessed well tinted by the active theme.
    readonly property color groupTile: {
        switch (Config.theme) {
        case "white":
            return "#eff0f3";
        case "black":
            return "#1d1d20";
        case "accent":
            return Qt.rgba(accent.r, accent.g, accent.b, glassLight ? 0.22 : 0.32);
        case "md3":
            return m3secondaryContainer;
        default:
            return glassLight ? Qt.rgba(0, 0, 0, 0.065) : Qt.rgba(1, 1, 1, 0.12);
        }
    }
    readonly property color groupTileBorder: {
        if (Config.theme === "white")
            return Qt.rgba(0, 0, 0, 0.08);
        if (Config.theme === "black")
            return Qt.rgba(1, 1, 1, 0.12);
        if (Config.theme === "accent")
            return Qt.rgba(1, 1, 1, glassLight ? 0.4 : 0.18);
        if (Config.theme === "md3")
            return m3primary;
        return glassLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.15);
    }
    readonly property color runningZoneBg: {
        switch (Config.theme) {
        case "white":
            return Qt.rgba(0, 0, 0, 0.055);
        case "black":
            return Qt.rgba(1, 1, 1, 0.09);
        case "accent":
            return Qt.rgba(accent.r, accent.g, accent.b, glassLight ? 0.16 : 0.24);
        case "md3":
            return Qt.rgba(m3secondaryContainer.r, m3secondaryContainer.g, m3secondaryContainer.b, md3Glass ? 0.54 : 0.80);
        default:
            return glassLight ? Qt.rgba(0, 0, 0, 0.055) : Qt.rgba(1, 1, 1, 0.095);
        }
    }
    readonly property color runningZoneBorder: {
        switch (Config.theme) {
        case "white":
            return Qt.rgba(0, 0, 0, 0.08);
        case "black":
            return Qt.rgba(1, 1, 1, 0.14);
        case "accent":
            return Qt.rgba(accent.r, accent.g, accent.b, glassLight ? 0.28 : 0.36);
        case "md3":
            return Qt.rgba(m3primary.r, m3primary.g, m3primary.b, 0.26);
        default:
            return glassLight ? Qt.rgba(0, 0, 0, 0.085) : Qt.rgba(1, 1, 1, 0.14);
        }
    }
    readonly property color pillBorder: Config.theme === "md3"
        ? Qt.rgba(m3outlineVariant.r, m3outlineVariant.g, m3outlineVariant.b, 0.55)
        : (glassLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.10))
    readonly property color danger: glassLight ? "#d9382e" : "#ff6b63"
    readonly property color dangerTint: glassLight ? Qt.rgba(0.85, 0.22, 0.18, 0.11) : Qt.rgba(1, 0.42, 0.39, 0.16)
    readonly property color dangerBorder: glassLight ? Qt.rgba(0.85, 0.22, 0.18, 0.25) : Qt.rgba(1, 0.42, 0.39, 0.32)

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
