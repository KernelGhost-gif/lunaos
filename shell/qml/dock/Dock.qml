// Floating Glass Dock with Juicy Layered SVG Icons & Spring Magnification
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Item {
    id: root
    property var activeApps: []
    property int hoveredIndex: -1
    signal launchApp(string appId)
    signal spotlightRequested()
    signal promptRequested()

    readonly property var apps: [
        { id: "files", title: "Files", icon: "../assets/app-icons/files.svg" },
        { id: "privacy", title: "Privacy", icon: "../assets/app-icons/privacy.svg" },
        { id: "notes", title: "Notes", icon: "../assets/app-icons/notes.svg" },
        { id: "photos", title: "Photos", icon: "../assets/app-icons/photos.svg" },
        { id: "music", title: "Music", icon: "../assets/app-icons/music.svg" },
        { id: "terminal", title: "Terminal", icon: "../assets/app-icons/terminal.svg" },
        { id: "settings", title: "Settings", icon: "../assets/app-icons/settings.svg" },
        { id: "about", title: "About", icon: "../assets/app-icons/about.svg" }
    ]

    width: dockRow.implicitWidth + 28
    height: Theme.dockHeight

    // Soft floating elevation shadows
    WindowShadow {
        anchors.fill: parent
        shadowRadius: 24
        intensity: luna.darkMode ? 1.0 : 0.48
    }

    // Frosted translucent glass shelf
    Rectangle {
        anchors.fill: parent
        radius: 24
        color: Theme.dockBg
        border.color: Theme.dockBorder
        border.width: 1

        // Subtle inner top sheen
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 1
            height: parent.height * 0.45
            radius: 23
            gradient: Gradient {
                GradientStop { position: 0.0; color: luna.darkMode ? "#20FFFFFF" : "#44FFFFFF" }
                GradientStop { position: 1.0; color: "#00FFFFFF" }
            }
        }
    }

    Row {
        id: dockRow
        anchors.centerIn: parent
        spacing: 8

        Repeater {
            model: root.apps
            delegate: Item {
                id: slot
                readonly property bool isOpen: root.activeApps.indexOf(modelData.id) >= 0
                readonly property int distance: root.hoveredIndex < 0 ? 99 : Math.abs(root.hoveredIndex - index)
                readonly property real iconSize: distance === 0 ? 64 : (distance === 1 ? 56 : (distance === 2 ? 51 : 48))

                width: Math.max(48, iconSize)
                height: 60

                // Subtle soft icon drop shadow on glass shelf
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 5
                    width: slot.iconSize * 0.72
                    height: 8
                    radius: 4
                    color: "#000000"
                    opacity: luna.darkMode ? 0.34 : 0.16
                }

                AppIcon {
                    id: iconArt
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: slot.distance === 0 ? 14 : (slot.distance === 1 ? 10 : 7)
                    width: slot.iconSize
                    height: slot.iconSize
                    source: modelData.icon
                    fullArtwork: true
                    scale: itemTap.pressed ? 0.86 : 1.0

                    Behavior on width {
                        NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
                    }
                    Behavior on anchors.bottomMargin {
                        NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                    }
                    Behavior on scale {
                        NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
                    }
                }

                // Tiny calm open indicator dot
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 1
                    width: slot.isOpen ? 4 : 0
                    height: 4
                    radius: 2
                    color: Theme.text
                    opacity: slot.isOpen ? 0.9 : 0
                    Behavior on width { NumberAnimation { duration: Theme.motionFast } }
                }

                // Floating glass tooltip
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.top
                    anchors.bottomMargin: 12
                    width: tipLabel.implicitWidth + 20
                    height: 26
                    radius: 8
                    color: Theme.windowBg
                    border.color: Theme.borderStrong
                    border.width: 1
                    opacity: itemHover.hovered ? 1 : 0
                    scale: itemHover.hovered ? 1 : 0.92
                    visible: opacity > 0.01

                    Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

                    Text {
                        id: tipLabel
                        anchors.centerIn: parent
                        text: modelData.title
                        font.family: Theme.uiFont
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: Theme.text
                    }
                }

                HoverHandler {
                    id: itemHover
                    cursorShape: Qt.PointingHandCursor
                    onHoveredChanged: {
                        if (hovered) root.hoveredIndex = index
                        else if (root.hoveredIndex === index) root.hoveredIndex = -1
                    }
                }
                TapHandler {
                    id: itemTap
                    onTapped: {
                        if (modelData.id === "files" || modelData.id === "privacy" || modelData.id === "terminal"
                            || modelData.id === "settings" || modelData.id === "about") {
                            root.launchApp(modelData.id)
                        } else {
                            root.launchApp("files")
                        }
                    }
                }

                Behavior on width {
                    NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic }
                }
            }
        }

        // Hairline shelf divider
        Rectangle {
            width: 1
            height: 38
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.borderStrong
            opacity: 0.7
        }

        // Spotlight
        Item {
            width: spotHover.hovered ? 58 : 48
            height: 60

            AppIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: spotHover.hovered ? 12 : 7
                width: spotHover.hovered ? 56 : 48
                height: width
                source: "../assets/app-icons/search.svg"
                fullArtwork: true
                Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutBack } }
                Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutBack } }
            }
            HoverHandler { id: spotHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.spotlightRequested() }
            Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
        }

        // Permission Request preview
        Item {
            width: lockHover.hovered ? 58 : 48
            height: 60

            AppIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: lockHover.hovered ? 12 : 7
                width: lockHover.hovered ? 56 : 48
                height: width
                source: "../assets/app-icons/lock.svg"
                fullArtwork: true
                Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutBack } }
                Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutBack } }
            }
            HoverHandler { id: lockHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.promptRequested() }
            Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
        }
    }
}
