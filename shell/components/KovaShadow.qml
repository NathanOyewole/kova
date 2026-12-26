// Adapted from Pond Interface (BSD-3-Clause), Copyright (c) 2026 Butterfly Interaction Inc.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

// Draw only the soft shadow so translucent cards never reveal a solid backing rectangle.
Item {
    id: root

    property real cornerRadius: 16
    property var shadows: []

    Repeater {
        model: root.shadows

        delegate: RectangularShadow {
            required property var modelData

            anchors.fill: parent
            offset: Qt.vector2d(modelData.x, modelData.y)
            radius: root.cornerRadius
            blur: modelData.blur
            spread: 0
            color: Qt.rgba(0, 0, 0, modelData.alpha)
            antialiasing: true
            cached: false
        }
    }
}
