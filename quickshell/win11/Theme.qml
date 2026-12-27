pragma Singleton
import QtQuick

QtObject {
    readonly property bool isLight: ShellState.lightMode

    // WinUI 3 Surface Tokens (Dark Acrylic vs. Light Mica)
    readonly property color acrylicBg:          isLight ? "#D9F3F3F3" : "#BF202020"
    readonly property color taskbarBg:          isLight ? "#E0EEEEEE" : "#CC1C1C1C"
    readonly property color footerBg:           isLight ? "#66E3E3E3" : "#59141414"
    readonly property color cardBg:             isLight ? "#B3FFFFFF" : "#12FFFFFF"
    readonly property color cardHover:          isLight ? "#E6FFFFFF" : "#1CFFFFFF"
    readonly property color cardSelected:       isLight ? "#240067C0" : "#28FFFFFF"
    readonly property color cardPressed:        isLight ? "#80FFFFFF" : "#0DFFFFFF"

    // Controls, Inputs & Overlay Surfaces
    readonly property color inputBg:            isLight ? "#D9FFFFFF" : "#991A1A1A"
    readonly property color sliderThumbBg:      isLight ? "#FFFFFF"   : "#3A3A3A"
    readonly property color badgeBg:            isLight ? "#EBF5F5F5" : "#D91C1C1C"
    readonly property color scrimBg:            isLight ? "#80EAEAEA" : "#8A141414"
    readonly property color thumbBg:            isLight ? "#18000000" : "#44000000"

    // WinUI 3 Elevation Strokes & SDF Drop Shadow
    readonly property color strokeOuter:        isLight ? "#1F000000" : "#24FFFFFF"
    readonly property color strokeTopHighlight: isLight ? "#CCFFFFFF" : "#33FFFFFF"
    readonly property color divider:            isLight ? "#14000000" : "#17FFFFFF"
    readonly property color shadowColor:        isLight ? "#22000000" : "#38000000"

    // Windows 11 Accents (Auto ColorQuantizer > Manual Custom Accent > Dark/Light Default)
    readonly property string _activeAccentHex:  (ShellState.autoWallpaperAccent && ShellState.autoAccentColor.length > 0)
                                                ? ShellState.autoAccentColor
                                                : ShellState.customAccent
    readonly property color accent:             _activeAccentHex.length > 0
                                                ? _activeAccentHex
                                                : (isLight ? "#0067C0" : "#60CDFF")
    readonly property color accentHover:        _activeAccentHex.length > 0
                                                ? (isLight ? Qt.darker(accent, 1.12) : Qt.lighter(accent, 1.12))
                                                : (isLight ? "#005A9E" : "#76D4FF")
    readonly property color accentText:         (accent.r * 0.299 + accent.g * 0.587 + accent.b * 0.114) > 0.55
                                                ? "#000000" : "#FFFFFF"
    readonly property color accentSoft:         Qt.rgba(accent.r, accent.g, accent.b, isLight ? 0.18 : 0.22)

    // Text Hierarchy
    readonly property color textPrimary:        isLight ? "#E4000000" : "#FFFFFF"
    readonly property color textSecondary:      isLight ? "#9E000000" : "#C8FFFFFF"
    readonly property color textTertiary:       isLight ? "#72000000" : "#8AFFFFFF"

    // Typography & Radii
    readonly property string fontFamily:        "Segoe UI Variable, Inter, Noto Sans"
    readonly property string iconFont:          "Symbols Nerd Font"
    readonly property int radiusFlyout:         12
    readonly property int radiusCard:           8
    readonly property int radiusControl:        4
}
