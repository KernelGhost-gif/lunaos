// LunaOS Wallpaper Switcher (Midnight Tide / Lunar Horizon / Silver Mist)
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

    Rectangle {
        anchors.fill: parent
        color: Theme.desktopBg
    }

    Image {
        anchors.fill: parent
        source: root.sources[Theme.clamp(root.wallpaperIndex, 0, root.sources.length - 1)]
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
    }
}
