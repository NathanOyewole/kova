// Adapted from Pond Interface (BSD-3-Clause), Copyright (c) 2026 Butterfly Interaction Inc.
import QtQuick
import "../theme"

// Pond-style soft action button with KOVA surface tokens.
Rectangle {
    id: root

    property string text: ""
    property string glyph: ""
    property bool accent: false
    property bool danger: false
    property bool interactive: true
    property real textOpacity: 0.86
    property alias hovered: pointer.containsMouse
    signal clicked

    implicitWidth: 140
    implicitHeight: 40
    radius: 10
    antialiasing: true
    opacity: root.interactive ? 1 : 0.38

    color: {
        if (pointer.containsMouse)
            return root.accent ? Tokens.liveAccentSoft : Tokens.controlHover;
        return root.accent ? Tokens.liveAccentSoft : Tokens.controlFill;
    }
    border.width: Tokens.borderWidth
    border.color: {
        if (root.accent)
            return Tokens.liveAccentGlow;
        if (root.danger && pointer.containsMouse)
            return Tokens.statusWarn;
        return Tokens.cardBorder;
    }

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

    Row {
        anchors.centerIn: parent
        spacing: Tokens.spaceSm

        Text {
            visible: root.glyph !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.glyph
            color: root.accent ? Tokens.liveAccent : root.danger ? Tokens.statusWarn : Tokens.liveTextSecondary
            font.family: Tokens.fontMono
            font.pixelSize: Tokens.textSm
            font.bold: true
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: root.accent ? Tokens.liveAccent : Tokens.liveTextPrimary
            opacity: root.textOpacity
            font.family: Tokens.fontSans
            font.pixelSize: Tokens.textSm
            font.weight: Font.Medium
        }
    }

    MouseArea {
        id: pointer
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
