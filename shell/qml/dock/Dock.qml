// macOS-style Floating Glass Dock with Smooth Hover Magnification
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
        { id: "files", title: "Files", icon: "../assets/icons/folder.svg", color: "#0A84FF", color2: "#1D4ED8" },
        { id: "privacy", title: "Privacy Center", icon: "../assets/icons/shield.svg", color: "#30D158", color2: "#0F766E" },
        { id: "terminal", title: "Terminal", icon: "../assets/icons/terminal.svg", color: "#2C3344", color2: "#111520" },
        { id: "settings", title: "System Settings", icon: "../assets/icons/settings.svg", color: "#64748B", color2: "#334155" },
        { id: "about", title: "About LunaOS", icon: "../assets/icons/info.svg", color: "#5E5CE6", color2: "#3730A3" }
    ]

    width: dockRow.implicitWidth + 24
    height: Theme.dockHeight

    // Soft floating drop shadow beneath glass shelf
    Rectangle {
        anchors.fill: parent
        anchors.margins: -10
        anchors.topMargin: -4
        radius: 30
        color: Theme.shadow
        opacity: 0.48
        z: -2
    }

    // Translucent frosted glass dock tray
    Rectangle {
        anchors.fill: parent
        radius: 22
        color: Theme.dockBg
        border.color: Theme.dockBorder
        border.width: 1

        // Crisp upper specular rim
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            anchors.topMargin: 1
            height: 1
            color: Theme.specularHighlight
        }
    }

    Row {
        id: dockRow
        anchors.centerIn: parent
        spacing: 9

        Repeater {
            model: root.apps
            delegate: Item {
                id: slot
                readonly property bool isOpen: root.activeApps.indexOf(modelData.id) >= 0
                readonly property int distance: root.hoveredIndex < 0 ? 99 : Math.abs(root.hoveredIndex - index)
                readonly property real iconSize: distance === 0 ? 60 : (distance === 1 ? 53 : 46)

                width: Math.max(46, iconSize)
                height: 58

                AppIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: slot.distance === 0 ? 11 : (slot.distance === 1 ? 8 : 6)
                    width: slot.iconSize
                    height: slot.iconSize
                    source: modelData.icon
                    backgroundColor: modelData.color
                    secondaryColor: modelData.color2
                    scale: itemTap.pressed ? 0.88 : 1.0

                    Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
                    Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 100 } }
                }

                // Classic tiny dot indicator underneath open apps
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 0
                    width: slot.isOpen ? 4 : 0
                    height: 4
                    radius: 2
                    color: Theme.text
                    opacity: slot.isOpen ? 0.88 : 0
                    Behavior on width { NumberAnimation { duration: Theme.motionFast } }
                }

                // Floating tooltip label
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.top
                    anchors.bottomMargin: 12
                    width: tipLabel.implicitWidth + 18
                    height: 24
                    radius: 7
                    color: Theme.windowBg
                    border.color: Theme.borderStrong
                    border.width: 1
                    opacity: itemHover.hovered ? 1 : 0
                    visible: opacity > 0.01

                    Behavior on opacity { NumberAnimation { duration: 120 } }

                    Text {
                        id: tipLabel
                        anchors.centerIn: parent
                        text: modelData.title
                        font.family: Theme.uiFont
                        font.pixelSize: 11.5
                        font.weight: Font.Medium
                        color: Theme.text
                    }
                }

                HoverHandler {
                    id: itemHover
                    cursorShape: Qt.PointingHandCursor
                    onHoveredChanged: {
                        if (hovered) {
                            root.hoveredIndex = index
                        } else if (root.hoveredIndex === index) {
                            root.hoveredIndex = -1
                        }
                    }
                }
                TapHandler {
                    id: itemTap
                    onTapped: root.launchApp(modelData.id)
                }

                Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
            }
        }

        // Hairline dock divider
        Rectangle {
            width: 1
            height: 36
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.borderStrong
        }

        // Spotlight utility icon
        Item {
            width: spotHover.hovered ? 56 : 46
            height: 58

            AppIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: spotHover.hovered ? 10 : 6
                width: spotHover.hovered ? 54 : 46
                height: width
                source: "../assets/icons/search.svg"
                backgroundColor: "#3B82F6"
                secondaryColor: "#1E3A8A"
                Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
                Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
            }
            HoverHandler { id: spotHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.spotlightRequested() }
            Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
        }

        // Broker Prompt Demo icon
        Item {
            width: lockHover.hovered ? 56 : 46
            height: 58

            AppIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: lockHover.hovered ? 10 : 6
                width: lockHover.hovered ? 54 : 46
                height: width
                source: "../assets/icons/lock.svg"
                backgroundColor: "#FF9F0A"
                secondaryColor: "#C2410C"
                Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
                Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
            }
            HoverHandler { id: lockHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.promptRequested() }
            Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
        }
    }
}
