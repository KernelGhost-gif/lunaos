// Latest macOS-style Clear Liquid Glass Menu Bar with Capsule Controls
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Rectangle {
    id: root
    property string activeTitle: "Privacy"
    property bool controlCenterOpen: false

    signal spotlightClicked()
    signal controlCenterClicked()
    signal aboutClicked()
    signal menuLaunch(string appId)

    height: Theme.menuBarHeight
    color: Theme.menuBarBg

    // Subtle crisp left-side menus
    Row {
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Rectangle {
            width: 32
            height: 24
            radius: 12
            color: markHover.hovered ? Theme.controlBgHover : "transparent"

            Image {
                anchors.centerIn: parent
                width: 15
                height: 15
                source: "../assets/lunaos-mark.svg"
                fillMode: Image.PreserveAspectFit
                smooth: true
            }
            HoverHandler { id: markHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.aboutClicked() }
        }

        Rectangle {
            width: activeLbl.implicitWidth + 16
            height: 24
            radius: 12
            color: "transparent"

            Text {
                id: activeLbl
                anchors.centerIn: parent
                text: root.activeTitle
                font.family: Theme.uiFont
                font.pixelSize: 13
                font.weight: Font.Bold
                color: Theme.text
            }
        }

        Repeater {
            model: [
                { label: "File", app: "files" },
                { label: "Apps", app: "apps" },
                { label: "View", app: "" },
                { label: "Window", app: "" },
                { label: "Help", app: "about" }
            ]
            delegate: Rectangle {
                width: itemTxt.implicitWidth + 16
                height: 24
                radius: 12
                color: itemHover.hovered ? Theme.controlBgHover : "transparent"

                Text {
                    id: itemTxt
                    anchors.centerIn: parent
                    text: modelData.label
                    font.family: Theme.uiFont
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    color: Theme.text
                    opacity: 0.92
                }
                HoverHandler { id: itemHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: {
                        if (modelData.app.length > 0) root.menuLaunch(modelData.app)
                    }
                }
            }
        }
    }

    // Right: Floating Liquid Glass capsule cluster
    Row {
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7

        // Live privacy dots pill (click dot to revoke immediately)
        Rectangle {
            visible: broker.micActive || broker.cameraActive || broker.screenActive
            height: 24
            width: dotRow.implicitWidth + 14
            radius: 12
            color: Theme.dockBg
            border.color: Theme.dockBorder
            border.width: 1

            Row {
                id: dotRow
                anchors.centerIn: parent
                spacing: 5

                Rectangle {
                    visible: broker.micActive
                    width: 7; height: 7; radius: 4; color: "#FF9F0A"
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: broker.stopCaptureKind("microphone") }
                }
                Rectangle {
                    visible: broker.cameraActive
                    width: 7; height: 7; radius: 4; color: "#30D158"
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: broker.stopCaptureKind("camera") }
                }
                Rectangle {
                    visible: broker.screenActive
                    width: 7; height: 7; radius: 4; color: "#38BDF8"
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: broker.stopCaptureKind("screen") }
                }
            }
        }

        // Controls capsule (Wi-Fi, Spotlight, Control Center)
        Rectangle {
            height: 24
            width: ctrlRow.implicitWidth + 14
            radius: 12
            color: Theme.dockBg
            border.color: Theme.dockBorder
            border.width: 1

            Row {
                id: ctrlRow
                anchors.centerIn: parent
                spacing: 8

                Image {
                    width: 13; height: 13
                    source: "image://lunaos-icons/wifi"
                    smooth: true
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.controlCenterClicked() }
                }
                Image {
                    width: 12; height: 12
                    source: "image://lunaos-icons/search"
                    smooth: true
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.spotlightClicked() }
                }
                Image {
                    width: 13; height: 13
                    source: "image://lunaos-icons/sliders"
                    smooth: true
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.controlCenterClicked() }
                }
            }
        }

        // Clock capsule
        Rectangle {
            height: 24
            width: clockRow.implicitWidth + 18
            radius: 12
            color: Theme.dockBg
            border.color: Theme.dockBorder
            border.width: 1

            Row {
                id: clockRow
                anchors.centerIn: parent
                spacing: 7

                Text {
                    text: luna.dateText
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: Theme.text
                }
                Text {
                    text: luna.clockText
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: Theme.text
                }
            }
        }
    }
}
