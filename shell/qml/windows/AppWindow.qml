// Rounded macOS-style Application Window with Left-Aligned Traffic Lights
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Item {
    id: root
    property string appId
    property string title
    property string subtitle: ""
    property url iconSource
    property Component contentComponent
    property var desktopController
    property bool active: true
    property bool minimized: false
    property bool maximized: false
    property real restoreX: x
    property real restoreY: y
    property real restoreWidth: width
    property real restoreHeight: height
    property real resizeStartWidth: 0
    property real resizeStartHeight: 0

    signal activated()
    signal closed()

    opacity: 0
    scale: 0.94
    visible: !minimized && opacity > 0.01

    function activateWindow() {
        minimized = false
        opacity = 1
        scale = 1
        activated()
    }
    function minimizeWindow() {
        minimized = true
    }
    function toggleMaximize() {
        if (!maximized && parent) {
            restoreX = x
            restoreY = y
            restoreWidth = width
            restoreHeight = height
            x = 8
            y = 8
            width = parent.width - 16
            height = parent.height - 16
            maximized = true
        } else {
            x = restoreX
            y = restoreY
            width = restoreWidth
            height = restoreHeight
            maximized = false
        }
    }
    function closeWindow() {
        closeAnimation.start()
    }

    Component.onCompleted: openAnimation.start()

    // Layered soft shadow
    Rectangle {
        anchors.fill: parent
        anchors.margins: -14
        anchors.topMargin: -6
        radius: Theme.windowRadius + 14
        color: Theme.shadow
        opacity: root.active ? 0.56 : 0.26
        z: -2
        Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
    }

    // Window body
    Rectangle {
        anchors.fill: parent
        radius: Theme.windowRadius
        color: Theme.windowBg
        border.color: root.active ? Theme.borderStrong : Theme.border
        border.width: 1
        clip: true

        // Top specular rim
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            anchors.topMargin: 1
            height: 1
            color: Theme.specularHighlight
            z: 5
        }

        // Unified translucent title bar
        Rectangle {
            id: titleBar
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: Theme.titleBarHeight
            color: "transparent"

            TrafficLights {
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                active: root.active
                onCloseClicked: root.closeWindow()
                onMinimizeClicked: root.minimizeWindow()
                onZoomClicked: root.toggleMaximize()
            }

            Row {
                anchors.centerIn: parent
                spacing: 7

                Text {
                    text: root.title
                    font.family: Theme.uiFont
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: root.active ? Theme.text : Theme.textMuted
                }
                Text {
                    visible: root.subtitle.length > 0
                    text: root.subtitle
                    font.family: Theme.monoFont
                    font.pixelSize: 10.5
                    color: Theme.textDim
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: Theme.border
            }

            DragHandler {
                target: root
                enabled: !root.maximized
                xAxis.minimum: 0
                xAxis.maximum: root.parent ? Math.max(0, root.parent.width - root.width) : 2000
                yAxis.minimum: 0
                yAxis.maximum: root.parent ? Math.max(0, root.parent.height - 60) : 1200
                onActiveChanged: if (active) root.activated()
            }
            TapHandler {
                acceptedButtons: Qt.LeftButton
                onTapped: root.activated()
                onDoubleTapped: root.toggleMaximize()
            }
        }

        Loader {
            id: contentLoader
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: titleBar.bottom
            anchors.bottom: parent.bottom
            sourceComponent: root.contentComponent
            onLoaded: {
                if (item && item.hasOwnProperty("desktop")) {
                    item.desktop = root.desktopController
                }
            }
        }
    }

    // Bottom-right corner resize handle
    Item {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: 18
        height: 18
        visible: !root.maximized

        DragHandler {
            target: null
            cursorShape: Qt.SizeFDiagCursor
            onActiveChanged: {
                if (active) {
                    root.resizeStartWidth = root.width
                    root.resizeStartHeight = root.height
                    root.activated()
                }
            }
            onTranslationChanged: {
                if (active && root.parent) {
                    const maxW = Math.max(360, root.parent.width - root.x)
                    const maxH = Math.max(260, root.parent.height - root.y)
                    root.width = Theme.clamp(root.resizeStartWidth + translation.x, 460, maxW)
                    root.height = Theme.clamp(root.resizeStartHeight + translation.y, 320, maxH)
                }
            }
        }
    }

    ParallelAnimation {
        id: openAnimation
        NumberAnimation { target: root; property: "opacity"; to: 1; duration: Theme.motionNormal; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "scale"; to: 1; duration: Theme.motionNormal; easing.type: Easing.OutBack }
    }
    ParallelAnimation {
        id: closeAnimation
        NumberAnimation { target: root; property: "opacity"; to: 0; duration: Theme.motionFast; easing.type: Easing.InCubic }
        NumberAnimation { target: root; property: "scale"; to: 0.94; duration: Theme.motionFast; easing.type: Easing.InCubic }
        onFinished: root.closed()
    }

    Behavior on x { enabled: root.maximized; NumberAnimation { duration: Theme.motionNormal; easing.type: Easing.OutCubic } }
    Behavior on y { enabled: root.maximized; NumberAnimation { duration: Theme.motionNormal; easing.type: Easing.OutCubic } }
    Behavior on width { enabled: root.maximized; NumberAnimation { duration: Theme.motionNormal; easing.type: Easing.OutCubic } }
    Behavior on height { enabled: root.maximized; NumberAnimation { duration: Theme.motionNormal; easing.type: Easing.OutCubic } }
}
