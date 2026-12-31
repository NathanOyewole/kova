// Adapted from Pond Interface (BSD-3-Clause), Copyright (c) 2026 Butterfly Interaction Inc.
import QtQuick
import "../theme"

// Nested surface used inside floating panels and rows.
Rectangle {
    id: root

    property bool interactive: false
    property bool clipContent: true

    readonly property bool hovered: hover.hovered

    color: hovered ? Tokens.cardHover : Tokens.cardFill
    border.width: Tokens.borderWidth
    border.color: hovered ? Tokens.panelBorder : Tokens.cardBorder
    radius: Tokens.radiusMd
    antialiasing: true
    clip: clipContent

    Behavior on color {
        ColorAnimation {
            duration: Tokens.animFast
            easing.type: Easing.OutCubic
        }
    }
    Behavior on border.color {
        ColorAnimation {
            duration: Tokens.animFast
            easing.type: Easing.OutCubic
        }
    }

    HoverHandler {
        id: hover
        enabled: root.interactive
    }
}
