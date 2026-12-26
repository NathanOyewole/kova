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
}
