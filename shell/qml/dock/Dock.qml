// Parabolic Liquid Glass Dock — continuous cursor-distance magnification.
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Item {
    id: root
    property var activeApps: []
    property int hoveredIndex: -1
    property real pointerX: -1
    property bool pointerInside: false
    property Item backdropItem: null
    signal launchApp(string appId)
    signal spotlightRequested()
    signal promptRequested()

    readonly property var apps: [
        { id: "files", title: "Files", icon: "../assets/app-icons/files.svg" },
        { id: "apps", title: "Apps", icon: "../assets/app-icons/apps.svg" },
        { id: "privacy", title: "Privacy", icon: "../assets/app-icons/privacy.svg" },
        { id: "notes", title: "Notes", icon: "../assets/app-icons/notes.svg" },
        { id: "photos", title: "Photos", icon: "../assets/app-icons/photos.svg" },
        { id: "music", title: "Music", icon: "../assets/app-icons/music.svg" },
        { id: "terminal", title: "Terminal", icon: "../assets/app-icons/terminal.svg" },
        { id: "settings", title: "Settings", icon: "../assets/app-icons/settings.svg" },
        { id: "about", title: "About", icon: "../assets/app-icons/about.svg" }
    ]

    width: dockRow.implicitWidth + 28
    height: 82

    LiquidGlass {
        anchors.fill: parent
        backdropItem: root.backdropItem
        cornerRadius: 27
        blurRadius: 2.6
        distortion: 2.1
        tint: Theme.dockGlassTint
        edgeColor: Theme.glassEdgeStrong
        animateSheen: true
    }

    HoverHandler {
        onHoveredChanged: {
            root.pointerInside = hovered
            if (!hovered)
                root.hoveredIndex = -1
        }
        onPointChanged: root.pointerX = point.position.x
    }

    Row {
        id: dockRow
        anchors.centerIn: parent
        spacing: 6

        Repeater {
            model: root.apps
            delegate: Item {
                id: slot
                width: 54
                height: 72
                readonly property bool isOpen: root.activeApps.indexOf(modelData.id) >= 0
                readonly property real centerX: slot.mapToItem(root, slot.width / 2, 0).x
                readonly property real distance: root.pointerInside ? Math.abs(root.pointerX - centerX) / 48.0 : 99.0
                readonly property real influence: Math.exp(-(distance * distance) / 2.0)
                readonly property real iconSize: 43 + 21 * influence
                readonly property real lift: 4 + 9 * influence
                readonly property bool selected: root.hoveredIndex === index

                AppIcon {
                    id: appArtwork
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: slot.lift
                    width: slot.iconSize
                    height: slot.iconSize
                    source: modelData.icon
                    fullArtwork: true
                    scale: itemTap.pressed ? 0.88 : 1.0
                    Behavior on width {
                        enabled: !Theme.reducedMotion
                        SpringAnimation { spring: 3.2; damping: 0.24; epsilon: 0.25 }
                    }
                    Behavior on height {
                        enabled: !Theme.reducedMotion
                        SpringAnimation { spring: 3.2; damping: 0.24; epsilon: 0.25 }
                    }
                    Behavior on anchors.bottomMargin {
                        enabled: !Theme.reducedMotion
                        SpringAnimation { spring: 3.0; damping: 0.28; epsilon: 0.25 }
                    }
                    Behavior on scale {
                        NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic }
                    }
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    width: slot.isOpen ? 4 : 0
                    height: 4
                    radius: 2
                    color: Theme.text
                    opacity: slot.isOpen ? 0.96 : 0
                    Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: appArtwork.top
                    anchors.bottomMargin: 8
                    width: tooltipText.implicitWidth + 22
                    height: 27
                    radius: 13.5
                    color: Theme.tooltipGlassTint
                    border.color: Theme.glassEdge
                    opacity: slot.selected ? 1 : 0
                    scale: slot.selected ? 1 : 0.88
                    visible: opacity > 0.01
                    Text {
                        id: tooltipText
                        anchors.centerIn: parent
                        text: modelData.title
                        color: Theme.text
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                    Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
                    Behavior on scale {
                        enabled: !Theme.reducedMotion
                        NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutBack }
                    }
                }

                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                    onHoveredChanged: {
                        if (hovered)
                            root.hoveredIndex = index
                        else if (root.hoveredIndex === index)
                            root.hoveredIndex = -1
                    }
                }
                TapHandler {
                    id: itemTap
                    onTapped: root.launchApp(modelData.id)
                }
            }
        }

        Rectangle {
            width: 1
            height: 42
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.glassDivider
        }

        Item {
            width: 54
            height: 72
            AppIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 7
                width: 46
                height: 46
                source: "../assets/app-icons/search.svg"
                fullArtwork: true
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.spotlightRequested() }
        }
        Item {
            width: 54
            height: 72
            AppIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 7
                width: 46
                height: 46
                source: "../assets/app-icons/lock.svg"
                fullArtwork: true
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.promptRequested() }
        }
    }
}
