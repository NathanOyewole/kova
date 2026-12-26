// Adapted from Pond Interface (BSD-3-Clause), Copyright (c) 2026 Butterfly Interaction Inc.
import QtQuick
import "../theme"

NumberAnimation {
    duration: Tokens.animNormal
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Tokens.motionCurve
}
