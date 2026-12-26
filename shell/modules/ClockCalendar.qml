import QtQuick
import QtQuick.Layouts
import "../theme"

Rectangle {
  id: root

  implicitWidth: 320
  implicitHeight: contentCol.implicitHeight + (Tokens.spaceLg * 2)
  color: Tokens.bgSurface
  radius: Tokens.radiusMd
  border.width: Tokens.borderWidth
  border.color: Tokens.borderSubtle

  property date now: new Date()
  property int currentDate: now.getDate()
  property int currentMonth: now.getMonth()
  property int currentYear: now.getFullYear()

  // calculate Monday-first offset and days in month
  property int firstWeekday: {
    let d = new Date(currentYear, currentMonth, 1).getDay()
    return d === 0 ? 6 : d - 1
  }
  property int daysInMonth: new Date(currentYear, currentMonth + 1, 0).getDate()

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

    // Hero Digital Clock
    Text {
      text: Qt.formatTime(root.now, "HH:mm:ss")
      color: Tokens.textPrimary
      font.family: Tokens.fontMono
      font.pixelSize: Tokens.textHero
      font.bold: true
    }

    // Uppercase Date Subheader
    Text {
      text: Qt.formatDate(root.now, "dddd / MM dd, yyyy").toUpperCase()
      color: Tokens.textSecondary
      font.family: Tokens.fontMono
      font.pixelSize: Tokens.textXs
    }

    Rectangle {
      Layout.fillWidth: true
      height: Tokens.borderWidth
      color: Tokens.borderSubtle
    }

    // Weekday Header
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
          color: Tokens.textMuted
          font.family: Tokens.fontMono
          font.pixelSize: Tokens.textXs
        }
      }

      // Calendar Days (42 cells max)
      Repeater {
        model: 42
        Rectangle {
           readonly property int dayNum: index - root.firstWeekday + 1
                    readonly property bool validDay: dayNum >= 1 && dayNum <= root.daysInMonth
                    readonly property bool isToday: validDay && dayNum === root.currentDay

                    Layout.fillWidth: true
                    height: 22
                    radius: Tokens.radiusSm
                    color: isToday ? Tokens.accent : "transparent"
                    visible: index < (root.firstWeekday + root.daysInMonth)

                    Text {
                        anchors.centerIn: parent
                        text: parent.validDay ? (parent.dayNum < 10 ? "0" + parent.dayNum : parent.dayNum) : ""
                        color: parent.isToday ? Tokens.bgBase : Tokens.textPrimary
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                        font.bold: parent.isToday
                      }
                    }
                  }
                }
              }
            }
