// Shader-backed Liquid Glass material for navigation and transient surfaces.
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Item {
    id: root
    property Item backdropItem: null
    property color tint: Theme.glassTint
    property color edgeColor: Theme.glassEdge
    property real cornerRadius: 24
    property real blurRadius: 2.0
    property real distortion: 1.7
    property bool animateSheen: false
    property real sheenPhase: 0
    clip: true

    ShaderEffectSource {
        id: backdropCapture
        anchors.fill: parent
        visible: false
        sourceItem: root.backdropItem
        live: root.backdropItem !== null && !Theme.reducedTransparency
        recursive: false
        smooth: true
        textureSize: Qt.size(
            Math.max(1, Math.round(root.width * 0.72)),
            Math.max(1, Math.round(root.height * 0.72))
        )
        sourceRect: {
            if (!root.backdropItem)
                return Qt.rect(0, 0, 1, 1)
            const origin = root.mapToItem(root.backdropItem, 0, 0)
            return Qt.rect(origin.x, origin.y, root.width, root.height)
        }
    }

    ShaderEffect {
        anchors.fill: parent
        visible: root.backdropItem !== null && !Theme.reducedTransparency
        property var source: backdropCapture
        property size resolution: Qt.size(Math.max(1, width), Math.max(1, height))
        property real blurRadius: root.blurRadius
        property real distortion: Theme.reducedTransparency ? 0 : root.distortion
        property real time: root.sheenPhase
        property real cornerRadius: root.cornerRadius
        fragmentShader: "qrc:/qt/qml/LunaOS/qml/shaders/liquidglass.frag.qsb"
    }

    Rectangle {
        anchors.fill: parent
        radius: root.cornerRadius
        color: Theme.reducedTransparency ? Theme.solidGlassTint : root.tint
    }

    Rectangle {
        anchors.fill: parent
        radius: root.cornerRadius
        color: "transparent"
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.glassTopSheen }
            GradientStop { position: 0.46; color: "#08FFFFFF" }
            GradientStop { position: 1.0; color: Theme.glassBottomShade }
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: root.cornerRadius * 0.72
        anchors.rightMargin: root.cornerRadius * 0.72
        anchors.topMargin: 1
        height: 1
        color: Theme.glassSpecular
    }

    Rectangle {
        anchors.fill: parent
        radius: root.cornerRadius
        color: "transparent"
        border.width: 1
        border.color: root.edgeColor
    }

    HoverHandler {
        onHoveredChanged: {
            if (hovered && root.animateSheen && !Theme.reducedMotion)
                sheenAnimation.restart()
        }
    }

    NumberAnimation {
        id: sheenAnimation
        target: root
        property: "sheenPhase"
        from: 0
        to: 6.283
        duration: 1150
        easing.type: Easing.OutCubic
    }
}
