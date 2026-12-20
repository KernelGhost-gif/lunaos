// Calm, Minimal Translucent Menu Bar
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

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: Theme.menuBarBorder
    }

    // Left: Crescent mark + active app name + understated menus
    Row {
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Rectangle {
            width: 30
            height: 22
            radius: 5
            color: markHover.hovered ? Theme.controlBgHover : "transparent"

            Image {
                anchors.centerIn: parent
                width: 14
                height: 14
                source: "../assets/lunaos-mark.svg"
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            HoverHandler { id: markHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.aboutClicked() }
        }

        Rectangle {
            width: activeLbl.implicitWidth + 16
            height: 22
            radius: 5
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
                { label: "Edit", app: "" },
                { label: "View", app: "" },
                { label: "Window", app: "" },
                { label: "Help", app: "about" }
            ]
            delegate: Rectangle {
                width: itemTxt.implicitWidth + 14
                height: 22
                radius: 5
                color: itemHover.hovered ? Theme.controlBgHover : "transparent"

                Text {
                    id: itemTxt
                    anchors.centerIn: parent
                    text: modelData.label
                    font.family: Theme.uiFont
                    font.pixelSize: 13
                    font.weight: Font.Normal
                    color: Theme.text
                    opacity: 0.90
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

    // Right: Subtle privacy indicator dot + Wi-Fi + Search + Control Center + Clock
    Row {
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            visible: broker.micActive || broker.cameraActive || broker.screenActive

            Rectangle {
                visible: broker.micActive
                width: 7; height: 7; radius: 3.5; color: "#FF9F0A"
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: broker.stopCaptureKind("microphone") }
            }
            Rectangle {
                visible: broker.cameraActive
                width: 7; height: 7; radius: 3.5; color: "#30D158"
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: broker.stopCaptureKind("camera") }
            }
            Rectangle {
                visible: broker.screenActive
                width: 7; height: 7; radius: 3.5; color: "#38BDF8"
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: broker.stopCaptureKind("screen") }
            }
        }

        Rectangle {
            width: 24; height: 22; radius: 5
            color: wifiHover.hovered ? Theme.controlBgHover : "transparent"
            Image { anchors.centerIn: parent; width: 14; height: 14; source: "image://lunaos-icons/wifi"; smooth: true }
            HoverHandler { id: wifiHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.controlCenterClicked() }
        }

        Rectangle {
            width: 24; height: 22; radius: 5
            color: searchHover.hovered ? Theme.controlBgHover : "transparent"
            Image { anchors.centerIn: parent; width: 13; height: 13; source: "image://lunaos-icons/search"; smooth: true }
            HoverHandler { id: searchHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.spotlightClicked() }
        }

        Rectangle {
            width: 26; height: 22; radius: 5
            color: (root.controlCenterOpen || ccHover.hovered) ? Theme.controlBgHover : "transparent"
            Image { anchors.centerIn: parent; width: 14; height: 14; source: "image://lunaos-icons/sliders"; smooth: true }
            HoverHandler { id: ccHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.controlCenterClicked() }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: 2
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
