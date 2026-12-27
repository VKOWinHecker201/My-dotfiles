import QtQuick
import Quickshell

Scope {
    id: accentScope

    readonly property string resolvedSource: {
        const p = (ShellState.wallpaperPath || "").trim()
        if (!p) return ""
        return p.startsWith("file://") ? p : ("file://" + p)
    }

    ColorQuantizer {
        id: quantizer
        source: accentScope.resolvedSource
        depth: 3           // 2^3 = 8 dominant wallpaper tones
        rescaleSize: 64    // Fast 64x64 rescale
        onColorsChanged: accentScope.recomputeAccent()
    }

    Connections {
        target: ShellState
        function onLightModeChanged() {
            accentScope.recomputeAccent()
        }
        function onWallpaperPathChanged() {
            accentScope.recomputeAccent()
        }
    }

    function toHex(c) {
        const ch = (v) => {
            const n = Math.max(0, Math.min(255, Math.round(v * 255)))
            return (n < 16 ? "0" : "") + n.toString(16).toUpperCase()
        }
        return "#" + ch(c.r) + ch(c.g) + ch(c.b)
    }

    function tuneForTheme(c, isLight) {
        const h = (c.hslHue >= 0) ? c.hslHue : 0.58
        const baseSat = isNaN(c.hslSaturation) ? 0.5 : c.hslSaturation
        const baseLight = isNaN(c.hslLightness) ? 0.5 : c.hslLightness

        // Preserve vibrant wallpaper hue while enforcing WinUI 3 readability in Dark vs. Light mode
        const sat = Math.max(0.42, Math.min(0.88, baseSat < 0.12 ? 0.15 : (baseSat * 1.15)))
        const light = isLight
            ? Math.max(0.32, Math.min(0.45, baseLight * 0.78))
            : Math.max(0.60, Math.min(0.75, 0.56 + baseLight * 0.24))

        return Qt.hsla(h, sat, light, 1.0)
    }

    function recomputeAccent() {
        const raw = quantizer.colors
        if (!raw || raw.length === 0) return

        const isLight = ShellState.lightMode
        const scored = []
        const seenHex = {}

        for (let i = 0; i < raw.length; i++) {
            const c = raw[i]
            if (!c) continue
            const sat = isNaN(c.hslSaturation) ? 0 : c.hslSaturation
            const light = isNaN(c.hslLightness) ? 0.5 : c.hslLightness

            // Favor saturated mid-tones over near-black, near-white, or flat grays
            const midToneFactor = 1.0 - Math.min(1.0, Math.abs(light - 0.5) * 1.75)
            const score = (sat * 1.55) + (midToneFactor * 0.65)

            const tuned = tuneForTheme(c, isLight)
            const hex = toHex(tuned)
            if (!seenHex[hex]) {
                seenHex[hex] = true
                scored.push({ score: score, hex: hex, rawHex: toHex(c) })
            }
        }

        if (scored.length === 0) return
        scored.sort((a, b) => b.score - a.score)

        ShellState.autoAccentColor = scored[0].hex
        ShellState.extractedPalette = scored.slice(0, 6).map(item => item.hex)
    }
}
