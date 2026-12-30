// Adapted from Pond Interface (BSD-3-Clause), Copyright (c) 2026 Butterfly Interaction Inc.
import QtQuick
import Quickshell
import "../theme"
import "../core"

// Floating translucent KOVA card. Pair with BackgroundEffect.blurRegion for real glass.
Rectangle {
    id: root

    property bool glass: true
    property bool shadow: true
    property bool showBorder: true
    property bool clipContent: false

    color: "transparent"
    radius: Tokens.radiusLg
    antialiasing: true
    clip: clipContent

    readonly property Region blurRegion: Region {
        item: root
        radius: root.radius
    }

    KovaShadow {
        anchors.fill: parent
        visible: root.shadow && !KovaState.eco
        cornerRadius: root.radius
        shadows: Tokens.panelShadows
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.glass ? Tokens.panelSurface : Tokens.liveBgSurface
        antialiasing: true
        border.width: root.showBorder && !root.glass ? Tokens.borderWidth : 0
        border.color: Tokens.panelBorder
        clip: root.clipContent

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, parent.radius - 1)
            color: "transparent"
            border.width: root.showBorder ? Tokens.borderWidth : 0
            border.color: Tokens.cardBorder
            visible: root.glass && root.showBorder
        }

        GradientFill {
            radius: root.radius
            fill: root.glass ? Tokens.panelGradient : null
        }

        PanelBorder {
            visible: root.glass && root.showBorder
            radius: root.radius
            color: Tokens.panelBorder
        }
    }
}
