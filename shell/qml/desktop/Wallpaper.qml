// Animated Ambient Silk Wallpaper with Soft Drifting Light Orbs
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Item {
    id: root
    property int wallpaperIndex: 0

    readonly property var sources: [
        "../assets/wallpapers/midnight-tide.svg",
        "../assets/wallpapers/lunar-horizon.svg",
        "../assets/wallpapers/silver-mist.svg"
    ]

    clip: true

    Rectangle {
        anchors.fill: parent
        color: Theme.desktopBg
    }

    Image {
        id: wallImage
        anchors.fill: parent
        source: root.sources[Theme.clamp(root.wallpaperIndex, 0, root.sources.length - 1)]
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
    }

    // Soft gently drifting atmospheric light orbs (disabled under reducedMotion)
    Rectangle {
        width: root.width * 0.44
        height: width
        radius: width * 0.5
        color: "#38BDF8"
        opacity: luna.darkMode ? 0.14 : 0.10
        x: root.width * 0.52
        y: root.height * -0.14

        SequentialAnimation on x {
            running: !Theme.reducedMotion
            loops: Animation.Infinite
            NumberAnimation { to: root.width * 0.60; duration: 9000; easing.type: Easing.InOutSine }
            NumberAnimation { to: root.width * 0.48; duration: 9000; easing.type: Easing.InOutSine }
        }
    }

    Rectangle {
        width: root.width * 0.48
        height: width
        radius: width * 0.5
        color: "#C084FC"
        opacity: luna.darkMode ? 0.13 : 0.08
        x: root.width * -0.06
        y: root.height * 0.42

        SequentialAnimation on y {
            running: !Theme.reducedMotion
            loops: Animation.Infinite
            NumberAnimation { to: root.height * 0.34; duration: 11000; easing.type: Easing.InOutSine }
            NumberAnimation { to: root.height * 0.48; duration: 11000; easing.type: Easing.InOutSine }
        }
    }
}
