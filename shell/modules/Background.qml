import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../components"

// KOVA desktop backdrop rendered on the background layer (no wallpaper daemon needed).
Variants {
    model: Quickshell.screens

    delegate: PanelWindow {
        required property var modelData

        screen: modelData
        anchors {
            top: true
            left: true
            right: true
            bottom: true
        }
        color: Tokens.liveBgBase
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "kova-background"
        mask: Region {}

        BrandBackdrop {}
    }
}
