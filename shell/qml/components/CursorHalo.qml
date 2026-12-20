// Non-interactive pointer lens; the native Wayland cursor remains authoritative.
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Item {
    id: root
    property real pointerX: -40
    property real pointerY: -40
    property bool pointerVisible: false

    HoverHandler {
        onHoveredChanged: {
            if (!hovered) {
                root.pointerVisible = false
                idleTimer.stop()
            }
        }
        onPointChanged: {
            root.pointerX = point.position.x
            root.pointerY = point.position.y
            root.pointerVisible = true
            idleTimer.restart()
        }
    }

    Timer {
        id: idleTimer
        interval: 800
        repeat: false
        onTriggered: root.pointerVisible = false
    }

    Item {
        x: root.pointerX - width / 2
        y: root.pointerY - height / 2
        width: 34
        height: 34
        opacity: root.pointerVisible ? 1 : 0
        scale: root.pointerVisible ? 1 : 0.62

        Behavior on x {
            enabled: !Theme.reducedMotion
            NumberAnimation { duration: 72; easing.type: Easing.OutCubic }
        }
        Behavior on y {
            enabled: !Theme.reducedMotion
            NumberAnimation { duration: 72; easing.type: Easing.OutCubic }
        }
        Behavior on opacity { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
        Behavior on scale {
            enabled: !Theme.reducedMotion
            NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutBack; easing.overshoot: 1.08 }
        }

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Theme.cursorHaloFill
            border.width: 1
            border.color: Theme.cursorHaloEdge
        }
        Rectangle {
            anchors.centerIn: parent
            width: 4
            height: 4
            radius: 2
            color: Theme.cursorHaloDot
        }
    }
}
