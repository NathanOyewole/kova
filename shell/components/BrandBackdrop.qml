import QtQuick
import "../theme"
import "../core"

// Shared KOVA backdrop: use the shipped wallpaper asset with a token-accurate
// fallback for previews or incomplete installs.
Item {
    id: root

    anchors.fill: parent

    readonly property string defaultWallpaper: "file:///usr/share/kova/branding/wallpapers/default-dark/kova-dark.png"
    readonly property string wallpaperSource: {
        var wall = KovaState.wallpaperPath;
        if (!wall || wall.length === 0)
            return defaultWallpaper;
        return wall.indexOf("file://") === 0 ? wall : "file://" + wall;
    }

    Item {
        anchors.fill: parent
        visible: wallpaperLoader.status !== Image.Ready

        Rectangle {
            anchors.fill: parent
            color: Tokens.liveBgBase
            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: "#0E0E12"
                }
                GradientStop {
                    position: 0.52
                    color: Tokens.liveBgBase
                }
                GradientStop {
                    position: 1.0
                    color: Tokens.liveBgBack
                }
            }
        }

        // Broad, soft accent ambient behind the grid.
        Rectangle {
            width: parent.height * 0.95
            height: width
            radius: width / 2
            x: parent.width - width * 0.62
            y: -height * 0.48
            color: Tokens.liveAccent
            opacity: KovaState.eco ? 0.02 : 0.035
            antialiasing: true
        }

        // Engineered grid lines keep the desktop intentionally technical.
        Item {
            anchors.fill: parent
            opacity: KovaState.eco ? 0.35 : 0.7

            Repeater {
                model: 13
                Rectangle {
                    required property int index
                    x: parent.width * index / 12
                    width: 1
                    height: parent.height
                    color: Tokens.liveBorderSubtle
                    opacity: 0.16
                }
            }

            Repeater {
                model: 9
                Rectangle {
                    required property int index
                    y: parent.height * index / 8
                    width: parent.width
                    height: 1
                    color: Tokens.liveBorderSubtle
                    opacity: 0.13
                }
            }
        }

        Rectangle {
            x: parent.width * 0.08
            y: parent.height * 0.5
            width: parent.width * 0.84
            height: 1
            color: Tokens.liveAccent
            opacity: 0.16
        }
    }

    Image {
        id: wallpaperLoader
        anchors.fill: parent
        source: root.wallpaperSource
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        smooth: true
        mipmap: true
        visible: status === Image.Ready
    }
}
