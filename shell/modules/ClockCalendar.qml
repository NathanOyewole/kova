import QtQuick
import QtQuick.Layouts
import "../theme"
import "../components"

KovaPanel {
    id: root

    implicitWidth: 340
    implicitHeight: contentCol.implicitHeight + (Tokens.spaceLg * 2)

    property date now: new Date()
    property int currentDay: now.getDate()
    property int currentMonth: now.getMonth()
    property int currentYear: now.getFullYear()

    // Monday-first offset and days in month
    readonly property int firstWeekday: {
        const d = new Date(currentYear, currentMonth, 1).getDay()
        return d === 0 ? 6 : d - 1
    }
    readonly property int daysInMonth: new Date(currentYear, currentMonth + 1, 0).getDate()

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    ColumnLayout {
        id: contentCol
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: Tokens.spaceLg
        }
        spacing: Tokens.spaceMd

        // Hero clock + seconds chip
        RowLayout {
            Layout.fillWidth: true

            ColumnLayout {
                spacing: 1

                Text {
                    text: Qt.formatTime(root.now, "HH:mm")
                    color: Tokens.liveTextPrimary
                    font.family: Tokens.fontSans
                    font.pixelSize: Tokens.textHero
                    font.weight: Font.DemiBold
                    font.letterSpacing: -1
                }

                Text {
                    text: Qt.formatDate(root.now, "dddd / MMMM dd, yyyy").toUpperCase()
                    color: Tokens.liveTextSecondary
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textXs
                    font.letterSpacing: 0.5
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: 48
                Layout.preferredHeight: 30
                radius: 10
                color: Tokens.controlFill
                border.width: Tokens.borderWidth
                border.color: Tokens.cardBorder

                Text {
                    anchors.centerIn: parent
                    text: Qt.formatTime(root.now, "ss")
                    color: Tokens.liveAccent
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textSm
                    font.bold: true
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Tokens.borderWidth
            color: Tokens.cardBorder
        }

        // Weekday header
        GridLayout {
            Layout.fillWidth: true
            columns: 7
            rowSpacing: Tokens.spaceXs
            columnSpacing: Tokens.spaceXs

            Repeater {
                model: ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: Tokens.liveTextMuted
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textXs
                    font.weight: Font.Medium
                }
            }

            Repeater {
                model: 42

                Rectangle {
                    id: dayCell
                    readonly property int dayNum: index - root.firstWeekday + 1
                    readonly property bool validDay: dayNum >= 1 && dayNum <= root.daysInMonth
                    readonly property bool isToday: validDay && dayNum === root.currentDay

                    Layout.fillWidth: true
                    Layout.preferredHeight: 24
                    radius: Tokens.radiusSm
                    color: isToday ? Tokens.liveAccent
                                   : dayHover.hovered && validDay ? Tokens.controlFill
                                   : "transparent"

                    Behavior on color {
                        ColorAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
                    }

                    HoverHandler {
                        id: dayHover
                        enabled: dayCell.validDay
                    }

                    Text {
                        anchors.centerIn: parent
                        text: dayCell.validDay ? (dayCell.dayNum < 10 ? "0" + dayCell.dayNum : dayCell.dayNum) : ""
                        color: dayCell.isToday ? Tokens.liveBgBase
                                               : dayCell.validDay ? Tokens.liveTextSecondary
                                               : "transparent"
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                        font.bold: dayCell.isToday
                    }
                }
            }
        }
    }
}
