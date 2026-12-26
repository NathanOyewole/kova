import QtQuick
import QtQuick.Layouts
import "../theme"
import "../core"

Rectangle {
    id: root

    implicitWidth: 320
    implicitHeight: contentCol.implicitHeight + (Tokens.spaceLg * 2)
    color: Tokens.bgSurface
    radius: Tokens.radiusMd
    border.width: Tokens.borderWidth
    border.color: Tokens.borderSubtle

    // Reusable key-value telemetry row
    component DataRow: RowLayout {
        property string keyText: ""
        property string valText: ""
        property color valColor: Tokens.textPrimary

        Layout.fillWidth: true

        Text {
            text: keyText
            color: Tokens.textSecondary
            font.family: Tokens.fontMono
            font.pixelSize: Tokens.textXs
        }

        Item { Layout.fillWidth: true }

        Text {
            text: valText
            color: valColor
            font.family: Tokens.fontMono
            font.pixelSize: Tokens.textXs
        }
    }

    ColumnLayout {
        id: contentCol
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: Tokens.spaceLg
        }
        spacing: Tokens.spaceSm

        // Header
        RowLayout {
            Layout.fillWidth: true

            Text {
                text: "DEVELOPMENT / GIT"
                color: Tokens.textMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
                font.bold: true
            }

            Item { Layout.fillWidth: true }

            Text {
                text: KovaState.gitDirty ? "DIRTY" : "CLEAN"
                color: KovaState.gitDirty ? Tokens.statusWarn : Tokens.accent
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: Tokens.borderWidth
            color: Tokens.borderSubtle
        }

        DataRow {
            keyText: "REPOSITORY"
            valText: KovaState.gitRepo
        }

        DataRow {
            keyText: "BRANCH"
            valText: KovaState.gitBranch
            valColor: Tokens.accent
        }

        DataRow {
            keyText: "CHANGES"
            valText: KovaState.gitModified + " MODIFIED"
        }

        DataRow {
            keyText: "COMMITS"
            valText: KovaState.gitAhead + " AHEAD"
        }
    }
}
