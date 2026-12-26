import QtQuick
import QtQuick.Layouts
import Quickshell
import "../theme"
import "../core"

PanelWindow {
    id: drawer

    anchors {
        top: true
        left: true
        bottom: true
    }

    margins {
        top: 38
        left: Tokens.spaceSm
        bottom: Tokens.spaceSm
    }

    implicitWidth: 344
    color: "transparent"
    visible: KovaState.drawerOpen

    // Frosted Glass Container
    Rectangle {
        id: container
        anchors.fill: parent
        color: Tokens.bgGlass
        radius: Tokens.radiusLg
        border.width: Tokens.borderWidth
        border.color: Tokens.borderSubtle
        clip: true

        opacity: KovaState.drawerOpen ? 1.0 : 0.0
        Behavior on opacity {
            NumberAnimation { duration: Tokens.animFast }
        }

        Flickable {
            anchors {
                fill: parent
                margins: Tokens.spaceMd
            }
            contentWidth: width
            contentHeight: widgetStack.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: widgetStack
                width: parent.width
                spacing: Tokens.spaceMd

                ClockCalendar { Layout.fillWidth: true }
                WorkspaceNavigator { Layout.fillWidth: true }
                QuickActions { Layout.fillWidth: true }
                Telemetry     { Layout.fillWidth: true }
                GitWidget     { Layout.fillWidth: true }
                Media         { Layout.fillWidth: true }
            }
        }
    }
}

