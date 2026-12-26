import QtQuick
import QtQuick.Layouts
import "../theme"
import "../core"
import "../components"

KovaPanel {
    id: root

    implicitWidth: 340
    implicitHeight: contentCol.implicitHeight + (Tokens.spaceLg * 2)

    component DataRow: RowLayout {
        property string keyText: ""
        property string valText: ""
        property color valColor: Tokens.textPrimary

        Layout.fillWidth: true

        Text {
            text: keyText
            color: Tokens.textMuted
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

        RowLayout {
            Layout.fillWidth: true

            Text {
                text: "DEVELOPMENT / GIT"
                color: Tokens.textMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
                font.bold: true
                font.letterSpacing: 0.6
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                implicitWidth: dirtyText.implicitWidth + Tokens.spaceMd
                implicitHeight: 22
                radius: 7
                color: KovaState.gitDirty ? Tokens.statusWarnSoft : Tokens.accentSoft
                border.width: Tokens.borderWidth
                border.color: KovaState.gitDirty ? Tokens.statusWarn : Tokens.accentGlow

                Text {
                    id: dirtyText
                    anchors.centerIn: parent
                    text: KovaState.gitDirty ? "DIRTY" : "CLEAN"
                    color: KovaState.gitDirty ? Tokens.statusWarn : Tokens.accent
                    font.family: Tokens.fontMono
                    font.pixelSize: 9
                    font.bold: true
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Tokens.borderWidth
            color: Tokens.cardBorder
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            Text {
                Layout.fillWidth: true
                text: KovaState.gitRepo
                color: Tokens.textPrimary
                font.family: Tokens.fontSans
                font.pixelSize: Tokens.textMd
                font.weight: Font.Medium
                elide: Text.ElideRight
            }

            Rectangle {
                implicitWidth: branchText.implicitWidth + Tokens.spaceMd
                implicitHeight: 24
                radius: 8
                color: Tokens.controlFill
                border.width: Tokens.borderWidth
                border.color: Tokens.cardBorder

                Text {
                    id: branchText
                    anchors.centerIn: parent
                    text: KovaState.gitBranch
                    color: Tokens.accent
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textXs
                    font.weight: Font.Medium
                }
            }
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
