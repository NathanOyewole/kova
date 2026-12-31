// Adapted from Pond Interface (BSD-3-Clause), Copyright (c) 2026 Butterfly Interaction Inc.
import QtQuick
import "../theme"

// KOVA switch: monochrome track, lime active state.
Rectangle {
    id: root

    property bool checked: false
    property bool busy: false
    property int animationDuration: 200
    readonly property bool hovered: toggleMouse.containsMouse && root.enabled
    signal toggled(bool checked)

    implicitWidth: 44
    implicitHeight: 24
    radius: height / 2
    antialiasing: true

    color: root.checked ? Tokens.liveAccentSoft : Qt.rgba(1, 1, 1, root.hovered ? 0.10 : 0.06)
    border.width: Tokens.borderWidth
    border.color: root.checked ? (root.hovered ? Tokens.liveAccent : Tokens.liveAccentGlow) : (root.hovered ? Tokens.liveBorderActive : Tokens.cardBorder)

    Behavior on color {
        ColorAnimation {
            duration: root.animationDuration
            easing.type: Easing.OutCubic
        }
    }
    Behavior on border.color {
        ColorAnimation {
            duration: Tokens.animFast
            easing.type: Easing.OutCubic
        }
    }

    Rectangle {
        id: knob
        x: 2 + (root.width - width - 4) * (root.checked ? 1 : 0)
        anchors.verticalCenter: parent.verticalCenter
        width: 18
        height: 18
        radius: 9
        antialiasing: true
        color: root.checked ? Tokens.liveAccent : Tokens.liveTextSecondary

        Behavior on x {
            NumberAnimation {
                duration: root.animationDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.toggleCurve
            }
        }
        Behavior on color {
            ColorAnimation {
                duration: root.animationDuration
                easing.type: Easing.OutCubic
            }
        }

        Rectangle {
            anchors.centerIn: parent
            width: root.checked ? 8 : 6
            height: 2
            radius: 1
            color: root.checked ? Tokens.liveBgBase : Tokens.liveBgSurface

            Behavior on width {
                NumberAnimation {
                    duration: Tokens.animFast
                    easing.type: Easing.OutCubic
                }
            }
        }
    }

    MouseArea {
        id: toggleMouse
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (!root.busy)
            root.toggled(!root.checked)
    }
}
