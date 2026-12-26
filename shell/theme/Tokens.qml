pragma Singleton
import QtQuick

QtObject {
    // 01. Color Palette — Dark Digital Futurism
    readonly property color bgBase:         "#09090B"
    readonly property color bgSurface:      "#111114"
    readonly property color bgElevated:     "#18181B"
    readonly property color bgGlass:        "#D909090B" // 85% opacity frosted base

    readonly property color textPrimary:    "#EDEDED"
    readonly property color textSecondary:  "#85858D"
    readonly property color textMuted:      "#52525B"

    readonly property color borderSubtle:   "#27272A"
    readonly property color borderActive:   "#3F3F46"

    // Functional Status & Accents
    readonly property color accent:         "#A3E635" // Operational / Active
    readonly property color statusWarn:     "#F59E0B" // High RAM / Temp warning
    readonly property color statusCrit:     "#EF4444" // Critical threshold

    // 02. Typography
    readonly property string fontSans:      "Geist, Inter, sans-serif"
    readonly property string fontMono:      "JetBrains Mono, monospace"

    readonly property int textXs:           10
    readonly property int textSm:           12
    readonly property int textMd:           14
    readonly property int textLg:           18
    readonly property int textHero:         32

    // 03. Spacing & Layout Scale
    readonly property int spaceXs:          4
    readonly property int spaceSm:          8
    readonly property int spaceMd:          12
    readonly property int spaceLg:          16
    readonly property int spaceXl:          24

    // 04. Geometry & Motion
    readonly property int radiusSm:         6
    readonly property int radiusMd:         8
    readonly property int radiusLg:         10
    readonly property int borderWidth:      1

    readonly property int animFast:         120
    readonly property int animNormal:       180
}
