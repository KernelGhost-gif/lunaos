// Frosted Glass Surface Panel with a live wallpaper lens.
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Rectangle {
    id: root
    property bool elevated: false
    property real panelRadius: Theme.panelRadius
    property Item backdropItem: null

    radius: panelRadius
    color: "transparent"
    border.color: elevated ? Theme.borderStrong : Theme.border
    border.width: 1
    clip: true

    LiquidGlass {
        anchors.fill: parent
        z: -1
        backdropItem: root.backdropItem
        cornerRadius: root.panelRadius
        blurRadius: root.elevated ? 2.4 : 1.7
        distortion: root.elevated ? 1.9 : 1.2
        tint: root.elevated ? Theme.popoverGlassTint : Theme.glassTint
        edgeColor: root.elevated ? Theme.glassEdgeStrong : Theme.glassEdge
        animateSheen: root.elevated
    }
}
