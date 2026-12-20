// Rounded macOS-style squircle app icon with glossy gradient highlight
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Item {
    id: root
    property url source
    property color backgroundColor: "#0A84FF"
    property color secondaryColor: Qt.darker(backgroundColor, 1.32)
    property real iconScale: 0.56
    property real cornerRatio: 0.24

    Rectangle {
        anchors.fill: parent
        radius: Math.round(width * root.cornerRatio)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.lighter(root.backgroundColor, 1.18) }
            GradientStop { position: 0.55; color: root.backgroundColor }
            GradientStop { position: 1.0; color: root.secondaryColor }
        }
        border.color: "#40FFFFFF"
        border.width: 1

        // Subtle upper glass sheen
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 1
            height: parent.height * 0.44
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#38FFFFFF" }
                GradientStop { position: 1.0; color: "#00FFFFFF" }
            }
        }

        Image {
            anchors.centerIn: parent
            width: Math.round(parent.width * root.iconScale)
            height: width
            source: root.source
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
        }
    }
}
