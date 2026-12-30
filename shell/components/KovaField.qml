// Adapted from Pond Interface (BSD-3-Clause), Copyright (c) 2026 Butterfly Interaction Inc.
import QtQuick
import "../theme"

// Pond-style rounded input field with KOVA focus ring.
Rectangle {
    id: root

    property alias text: editor.text
    property string placeholderText: ""
    property bool password: false
    property bool readOnly: false
    property bool invalid: false
    property alias active: editor.activeFocus
    signal accepted()
    signal edited()
    signal escapePressed()
    signal upPressed()
    signal downPressed()
    signal pageUpPressed()
    signal pageDownPressed()

    readonly property bool hovered: fieldHover.hovered
    readonly property bool focused: editor.activeFocus

    function focusEditor() {
        editor.forceActiveFocus(Qt.OtherFocusReason)
    }

    implicitWidth: 280
    implicitHeight: 44
    radius: Tokens.radiusMd
    antialiasing: true

    color: root.focused ? Tokens.fieldFocus
                        : root.hovered ? Tokens.controlHover : Tokens.fieldFill
    border.width: Tokens.borderWidth
    border.color: root.invalid ? Tokens.statusCrit
                               : root.focused ? Tokens.liveAccentGlow
                               : root.hovered ? Tokens.panelBorder : Tokens.cardBorder

    Behavior on color {
        ColorAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
    }
    Behavior on border.color {
        ColorAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
    }

    Text {
        x: Tokens.spaceMd
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - x - Tokens.spaceMd
        text: root.placeholderText
        visible: editor.text.length === 0
        color: Tokens.liveTextSecondary
        opacity: root.focused ? 0.45 : 0.72
        font.family: Tokens.fontSans
        font.pixelSize: Tokens.textSm
        elide: Text.ElideRight
    }

    TextInput {
        id: editor
        x: Tokens.spaceMd
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - x - Tokens.spaceMd
        color: root.password ? Tokens.liveAccent : Tokens.liveTextPrimary
        selectionColor: Tokens.liveAccentGlow
        selectedTextColor: Tokens.liveBgBase
        font.family: root.password ? Tokens.fontMono : Tokens.fontSans
        font.pixelSize: root.password ? Tokens.textMd : Tokens.textSm
        font.letterSpacing: root.password ? 2 : 0
        echoMode: root.password ? TextInput.Password : TextInput.Normal
        passwordCharacter: "•"
        readOnly: root.readOnly
        activeFocusOnTab: true
        clip: true
        onTextChanged: root.edited()
        onAccepted: root.accepted()
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                root.escapePressed()
                event.accepted = true
            } else if (event.key === Qt.Key_Up) {
                root.upPressed()
                event.accepted = true
            } else if (event.key === Qt.Key_Down) {
                root.downPressed()
                event.accepted = true
            } else if (event.key === Qt.Key_PageUp) {
                root.pageUpPressed()
                event.accepted = true
            } else if (event.key === Qt.Key_PageDown) {
                root.pageDownPressed()
                event.accepted = true
            }
        }
    }

    HoverHandler {
        id: fieldHover
        cursorShape: Qt.IBeamCursor
    }
    TapHandler {
        onTapped: editor.forceActiveFocus(Qt.MouseFocusReason)
    }
}
