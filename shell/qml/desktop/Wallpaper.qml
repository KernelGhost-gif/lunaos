// Animated Ambient Silk Wallpaper with Soft Radial Gradient Orbs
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

    // Feathered radial gradient light orbs (zero hard edges, smooth drift)
    Image {
        width: root.width * 0.62
        height: width
        source: "../assets/wallpapers/orb-cyan.svg"
        opacity: luna.darkMode ? 0.65 : 0.32
        x: root.width * 0.44
        y: root.height * -0.26
        smooth: true

        SequentialAnimation on x {
            running: !Theme.reducedMotion
            loops: Animation.Infinite
            NumberAnimation { to: root.width * 0.54; duration: 9500; easing.type: Easing.InOutSine }
            NumberAnimation { to: root.width * 0.42; duration: 9500; easing.type: Easing.InOutSine }
        }
    }

    Image {
        width: root.width * 0.66
        height: width
        source: "../assets/wallpapers/orb-violet.svg"
        opacity: luna.darkMode ? 0.58 : 0.24
        x: root.width * -0.18
        y: root.height * 0.30
        smooth: true

        SequentialAnimation on y {
            running: !Theme.reducedMotion
            loops: Animation.Infinite
            NumberAnimation { to: root.height * 0.22; duration: 11500; easing.type: Easing.InOutSine }
            NumberAnimation { to: root.height * 0.38; duration: 11500; easing.type: Easing.InOutSine }
        }
    }
}
