import QtQuick
import QtQuick.Layouts
import "../theme"
import "../core"
import "../components"

KovaPanel {
    id: root

    implicitWidth: 340
    implicitHeight: contentCol.implicitHeight + (Tokens.spaceLg * 2)

    readonly property bool gitWaiting: !KovaState.telemetryReady || KovaState.gitState === "waiting"
    readonly property bool gitReady: KovaState.gitReady
    readonly property bool gitNoRepo: KovaState.telemetryReady && KovaState.gitState === "no-repository"
    readonly property bool gitUnavailable: KovaState.telemetryReady && KovaState.gitState === "unavailable"
    readonly property bool gitError: KovaState.telemetryReady && KovaState.gitState === "error"

    readonly property string stateLabel: {
        if (gitWaiting)
            return "WAITING";
        if (gitReady)
            return KovaState.gitDirty ? "DIRTY" : "CLEAN";
        if (gitNoRepo)
            return "NO REPO";
        if (gitUnavailable)
            return "NO GIT";
        return "ERROR";
    }

    readonly property color stateColor: {
        if (gitReady)
            return KovaState.gitDirty ? Tokens.statusWarn : Tokens.liveAccent;
        return gitError ? Tokens.statusWarn : Tokens.liveTextSecondary;
    }

    readonly property color stateBackground: {
        if (gitReady)
            return KovaState.gitDirty ? Tokens.statusWarnSoft : Tokens.liveAccentSoft;
        return Tokens.controlFill;
    }

    readonly property color stateBorder: {
        if (gitReady)
            return KovaState.gitDirty ? Tokens.statusWarn : Tokens.liveAccentGlow;
        return Tokens.cardBorder;
    }

    readonly property string titleText: {
        if (gitWaiting)
            return "Waiting for telemetry";
        if (gitReady)
            return KovaState.gitRepo;
        if (gitNoRepo)
            return "No repository at ~";
        if (gitUnavailable)
            return "Git not installed";
        return "Git status unavailable";
    }

    readonly property string repoSummary: {
        if (gitReady)
            return KovaState.gitRepo;
        if (gitNoRepo)
            return "Not found at ~";
        return "--";
    }

    component DataRow: RowLayout {
        property string keyText: ""
        property string valText: ""
        property color valColor: Tokens.liveTextPrimary

        Layout.fillWidth: true

        Text {
            text: keyText
            color: Tokens.liveTextMuted
            font.family: Tokens.fontMono
            font.pixelSize: Tokens.textXs
        }

        Item {
            Layout.fillWidth: true
        }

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
                color: Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
                font.bold: true
                font.letterSpacing: 0.6
            }

            Item {
                Layout.fillWidth: true
            }

            Rectangle {
                implicitWidth: stateText.implicitWidth + Tokens.spaceMd
                implicitHeight: 22
                radius: 7
                color: root.stateBackground
                border.width: Tokens.borderWidth
                border.color: root.stateBorder

                Text {
                    id: stateText
                    anchors.centerIn: parent
                    text: root.stateLabel
                    color: root.stateColor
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
                text: root.titleText
                color: root.gitReady ? Tokens.liveTextPrimary : Tokens.liveTextSecondary
                font.family: Tokens.fontSans
                font.pixelSize: Tokens.textMd
                font.weight: Font.Medium
                elide: Text.ElideRight
            }

            Rectangle {
                visible: root.gitReady
                implicitWidth: branchText.implicitWidth + Tokens.spaceMd
                implicitHeight: 24
                radius: 8
                color: Tokens.controlFill
                border.width: Tokens.borderWidth
                border.color: Tokens.cardBorder

                Text {
                    id: branchText
                    anchors.centerIn: parent
                    text: KovaState.gitBranch || "detached"
                    color: Tokens.liveAccent
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textXs
                    font.weight: Font.Medium
                }
            }
        }

        DataRow {
            keyText: "REPOSITORY"
            valText: root.repoSummary
        }

        DataRow {
            keyText: "BRANCH"
            valText: root.gitReady ? KovaState.gitBranch : "--"
            valColor: root.gitReady ? Tokens.liveAccent : Tokens.liveTextPrimary
        }

        DataRow {
            keyText: "CHANGES"
            valText: root.gitReady ? KovaState.gitModified + " MODIFIED" : "--"
        }

        DataRow {
            keyText: "COMMITS"
            valText: root.gitReady ? KovaState.gitAhead + " AHEAD" : "--"
        }
    }
}
