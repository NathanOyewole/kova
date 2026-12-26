// Adapted from Pond Interface (BSD-3-Clause), Copyright (c) 2026 Butterfly Interaction Inc.
// Simplified gradient layer for KOVA glass panels without the optional dither shader.
import QtQuick

Item {
    id: root

    property Gradient fill: null
    property real radius: 16

    anchors.fill: parent
    z: -1
    visible: fill !== null

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"
        gradient: root.fill
        antialiasing: true
    }
}
