// macOS-style Thin Translucent Top Menu Bar with Live Privacy Dots
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Rectangle {
    id: root
    property string activeTitle: "Privacy Center"
    property bool controlCenterOpen: false

    signal spotlightClicked()
    signal controlCenterClicked()
    signal aboutClicked()
    signal menuLaunch(string appId)

    height: Theme.menuBarHeight
    color: Theme.menuBarBg
    border.color: Theme.menuBarBorder
    border.width: 0

    // Crisp bottom hairline divider
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: Theme.menuBarBorder
    }

    // Left: LunaOS mark + active app name + classic menu items
    Row {
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Rectangle {
            width: 30
            height: 22
            radius: 5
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
                { label: "Security", app: "privacy" },
                { label: "Window", app: "" }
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
                    font.pixelSize: 12.5
                    font.weight: Font.Medium
                    color: Theme.text
                    opacity: 0.92
                }

                HoverHandler { id: itemHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: {
                        if (modelData.app.length > 0) {
                            root.menuLaunch(modelData.app)
                        }
                    }
                }
            }
        }
    }

    // Right: Privacy capture dots + Wi-Fi + Spotlight + Control Center + Clock
    Row {
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        // macOS-style live privacy indicator dots (click to stop immediately)
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            visible: broker.micActive || broker.cameraActive || broker.screenActive

            Rectangle {
                visible: broker.micActive
                width: 9
                height: 9
                radius: 4.5
                color: "#FF9F0A"
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: broker.stopCaptureKind("microphone") }
            }
            Rectangle {
                visible: broker.cameraActive
                width: 9
                height: 9
                radius: 4.5
                color: "#30D158"
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: broker.stopCaptureKind("camera") }
            }
            Rectangle {
                visible: broker.screenActive
                width: 9
                height: 9
                radius: 4.5
                color: "#32ADE6"
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: broker.stopCaptureKind("screen") }
            }
        }

        // Wi-Fi icon
        Rectangle {
            width: 26
            height: 22
            radius: 5
            color: wifiHover.hovered ? Theme.controlBgHover : "transparent"
            Image {
                anchors.centerIn: parent
                width: 14
                height: 14
                source: "image://lunaos-icons/wifi"
                smooth: true
            }
            HoverHandler { id: wifiHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.controlCenterClicked() }
        }

        // Spotlight Search icon
        Rectangle {
            width: 26
            height: 22
            radius: 5
            color: searchHover.hovered ? Theme.controlBgHover : "transparent"
            Image {
                anchors.centerIn: parent
                width: 13
                height: 13
                source: "image://lunaos-icons/search"
                smooth: true
            }
            HoverHandler { id: searchHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.spotlightClicked() }
        }

        // Control Center sliders icon
        Rectangle {
            width: 28
            height: 22
            radius: 5
            color: (root.controlCenterOpen || ccHover.hovered) ? Theme.controlBgHover : "transparent"
            Image {
                anchors.centerIn: parent
                width: 14
                height: 14
                source: "image://lunaos-icons/sliders"
                smooth: true
            }
            HoverHandler { id: ccHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.controlCenterClicked() }
        }

        // Date & Clock
        Row {
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: 4
            spacing: 7

            Text {
                text: luna.dateText
                font.family: Theme.uiFont
                font.pixelSize: 12.5
                font.weight: Font.Medium
                color: Theme.text
            }
            Text {
                text: luna.clockText
                font.family: Theme.uiFont
                font.pixelSize: 12.5
                font.weight: Font.DemiBold
                color: Theme.text
            }
        }
    }
}
