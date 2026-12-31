// Adapted from Pond Interface (BSD-3-Clause), Copyright (c) 2026 Butterfly Interaction Inc.
import QtQuick
import QtQuick.Shapes

// The panel outline fades out towards the bottom edge.
Shape {
    id: root

    property real radius: 16
    property color color: "#733F3F46"
    property real outlineOpacity: 0.55

    anchors.fill: parent
    opacity: outlineOpacity
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeWidth: 1
        fillColor: "transparent"
        strokeGradient: LinearGradient {
            y2: root.height
            GradientStop {
                position: 0
                color: root.color
            }
            GradientStop {
                position: 1
                color: Qt.alpha(root.color, 0)
            }
        }
        PathRectangle {
            x: 0.5
            y: 0.5
            width: root.width - 1
            height: root.height - 1
            radius: Math.max(0, root.radius - 0.5)
        }
    }
}
