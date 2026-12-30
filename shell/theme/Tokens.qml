pragma Singleton
import QtQuick

QtObject {
    // 01. Color Palette — KOVA monochrome + functional lime
    readonly property color bgBack:          "#060607"
    readonly property color bgBase:          "#09090B"
    readonly property color bgSurface:       "#111114"
    readonly property color bgElevated:      "#18181B"
    readonly property color bgGlass:         "#CC111114" // 80% frosted panel base

    readonly property color textPrimary:     "#EDEDED"
    readonly property color textSecondary:   "#85858D"
    readonly property color textMuted:       "#52525B"

    readonly property color borderSubtle:    "#27272A"
    readonly property color borderActive:    "#3F3F46"

    // Pond-inspired glass surfaces, tuned to KOVA tokens
    readonly property color panelSurface:    "#C2111114"
    readonly property color panelBorder:     "#733F3F46"
    readonly property color panelOutline:    "#99EDEDED"
    readonly property color cardFill:        "#0DFFFFFF"
    readonly property color cardHover:       "#14FFFFFF"
    readonly property color cardBorder:      "#14FFFFFF"
    readonly property color rowHover:        "#0FFFFFFF"
    readonly property color controlFill:     "#0DFFFFFF"
    readonly property color controlHover:    "#1AFFFFFF"
    readonly property color fieldFill:       "#12FFFFFF"
    readonly property color fieldFocus:      "#1FFFFFFF"
    readonly property color sliderTrack:     "#14FFFFFF"
    readonly property Gradient panelGradient: Gradient {
        GradientStop { position: 0.0; color: "#D91B1B20" }
        GradientStop { position: 0.55; color: "#D9111114" }
        GradientStop { position: 1.0; color: "#E609090B" }
    }
    readonly property Gradient glowGradient: Gradient {
        GradientStop { position: 0.0; color: "#24A3E635" }
        GradientStop { position: 1.0; color: "#00A3E635" }
    }

    // Functional Status & Accents
    readonly property color accent:          "#A3E635" // Operational / Active
    readonly property color accentSoft:      "#26A3E635" // 15% lime tint
    readonly property color accentGlow:      "#4DA3E635" // 30% lime tint
    readonly property color statusWarn:      "#F59E0B" // High RAM / Temp warning
    readonly property color statusWarnSoft:  "#26F59E0B"
    readonly property color statusCrit:      "#EF4444" // Critical threshold
    readonly property color statusCritSoft:  "#26EF4444"

    // 02. Typography
    readonly property string fontSans:       "Inter, Geist, sans-serif"
    readonly property string fontMono:       "JetBrains Mono, monospace"

    readonly property int textXs:            10
    readonly property int textSm:            12
    readonly property int textMd:            14
    readonly property int textLg:            18
    readonly property int textHero:          34

    // 03. Spacing & Layout Scale
    readonly property int spaceXxs:          2
    readonly property int spaceXs:           4
    readonly property int spaceSm:           8
    readonly property int spaceMd:           12
    readonly property int spaceLg:           16
    readonly property int spaceXl:           24

    // 04. Geometry & Motion
    readonly property int radiusSm:          8
    readonly property int radiusMd:          12
    readonly property int radiusLg:          16
    readonly property int radiusXl:          22
    readonly property int borderWidth:       1

    readonly property int animFast:          120
    readonly property int animNormal:        220
    readonly property int animSlow:          320

    // Pond Interface motion curve: [x1, y1, x2, y2] in cubic-bezier spline form
    readonly property var motionCurve:       [0.2, 0, 0, 1, 1, 1]
    readonly property var toggleCurve:       [0.77, 0, 0.175, 1, 1, 1]

    // Layered soft shadows (kept light for low-RAM machines)
    readonly property var panelShadows: [
        { x: 0, y: 8, blur: 26, alpha: 0.16 },
        { x: 0, y: 2, blur: 8, alpha: 0.20 }
    ]
    readonly property var controlShadows: [
        { x: 0, y: 10, blur: 24, alpha: 0.12 },
        { x: 0, y: 4, blur: 8, alpha: 0.16 }
    ]

    // Dynamic adaptive palette — updated at runtime from matugen theme.json.
    // Components bind to these live* colors; the readonly tokens above remain
    // the canonical KOVA defaults mirrored in branding/tokens/colors.json.
    property color liveBgBack:        bgBack
    property color liveBgBase:        bgBase
    property color liveBgSurface:     bgSurface
    property color liveBgElevated:    bgElevated
    property color liveTextPrimary:   textPrimary
    property color liveTextSecondary: textSecondary
    property color liveTextMuted:     textMuted
    property color liveBorderSubtle:  borderSubtle
    property color liveBorderActive:  borderActive
    property color liveAccent:        accent
    property color liveAccentSoft:    accentSoft
    property color liveAccentGlow:    accentGlow

    function paletteValue(colors: var, key: string): string {
        if (!colors)
            return ""
        var entry = colors[key]
        if (typeof entry === "string")
            return entry
        if (entry && typeof entry === "object") {
            if (entry.default !== undefined) {
                if (typeof entry.default === "string")
                    return entry.default
                if (entry.default && typeof entry.default.color === "string")
                    return entry.default.color
                if (entry.default && typeof entry.default.hex === "string")
                    return entry.default.hex
            }
            if (entry.dark !== undefined) {
                if (typeof entry.dark === "string")
                    return entry.dark
                if (entry.dark && typeof entry.dark.color === "string")
                    return entry.dark.color
                if (entry.dark && typeof entry.dark.hex === "string")
                    return entry.dark.hex
            }
            if (typeof entry.color === "string")
                return entry.color
            if (typeof entry.hex === "string")
                return entry.hex
        }
        if (colors.dark && typeof colors.dark === "object") {
            const darkEntry = colors.dark[key]
            if (typeof darkEntry === "string")
                return darkEntry
            if (darkEntry && typeof darkEntry.color === "string")
                return darkEntry.color
            if (darkEntry && typeof darkEntry.hex === "string")
                return darkEntry.hex
        }
        return ""
    }

    function withAlpha(hex: string, alpha: real): var {
        if (!hex || hex.length < 7 || hex.charAt(0) !== "#")
            return hex
        var r = parseInt(hex.substring(1, 3), 16) / 255
        var g = parseInt(hex.substring(3, 5), 16) / 255
        var b = parseInt(hex.substring(5, 7), 16) / 255
        return Qt.rgba(r, g, b, alpha)
    }

    function applyTheme(colors: var): void {
        if (!colors)
            return
        var background = paletteValue(colors, "background")
        var surfaceLow = paletteValue(colors, "surface_container_low")
        var surface = paletteValue(colors, "surface")
        var surfaceHigh = paletteValue(colors, "surface_container_high")
        var surfaceContainer = paletteValue(colors, "surface_container")
        var onBackground = paletteValue(colors, "on_background")
        var onSurface = paletteValue(colors, "on_surface")
        var onSurfaceVariant = paletteValue(colors, "on_surface_variant")
        var outline = paletteValue(colors, "outline")
        var outlineVariant = paletteValue(colors, "outline_variant")
        var primary = paletteValue(colors, "primary")

        if (background !== "") {
            liveBgBack = background
            liveBgBase = background
        }
        if (surfaceLow !== "")
            liveBgSurface = surfaceLow
        else if (surface !== "")
            liveBgSurface = surface
        if (surfaceHigh !== "")
            liveBgElevated = surfaceHigh
        else if (surfaceContainer !== "")
            liveBgElevated = surfaceContainer
        else if (surface !== "")
            liveBgElevated = surface
        if (onBackground !== "") {
            liveTextPrimary = onBackground
            liveTextMuted = outlineVariant !== "" ? outlineVariant : onBackground
        } else if (onSurface !== "") {
            liveTextPrimary = onSurface
            liveTextMuted = outlineVariant !== "" ? outlineVariant : onSurface
        }
        if (onSurfaceVariant !== "")
            liveTextSecondary = onSurfaceVariant
        if (outlineVariant !== "")
            liveBorderSubtle = outlineVariant
        if (primary !== "") {
            liveAccent = primary
            liveAccentSoft = withAlpha(primary, 0.15)
            liveAccentGlow = withAlpha(primary, 0.30)
            liveBorderActive = primary
        } else if (outline !== "") {
            liveBorderActive = outline
        }
    }
}
