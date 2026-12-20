// Responsive Liquid Glass Dock — macOS-style parabolic pointer magnification.
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Item {
    id: root

    property var activeApps: []
    property int hoveredIndex: -1
    property real pointerX: -1000
    property bool pointerInside: false
    property Item backdropItem: null

    // The dock adapts to portrait and narrow desktop outputs instead of assuming 1440 px.
    readonly property real slotGap: parent && parent.width < 760 ? 3 : 5
    readonly property real slotWidth: parent
        ? Math.max(26, Math.min(48, (parent.width - 56 - 11 * slotGap) / 11))
        : 48
    readonly property real restingIconSize: Math.min(40, slotWidth * 0.84)
    readonly property real maximumIconSize: Math.min(58, slotWidth + 9)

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

    width: dockRow.implicitWidth + 32
    height: 108

    WindowShadow {
        anchors.fill: glassSurface
        shadowRadius: 28
        intensity: 0.72
    }

    LiquidGlass {
        id: glassSurface
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 78
        backdropItem: root.backdropItem
        cornerRadius: 27
        blurRadius: 2.8
        distortion: 2.2
        tint: Theme.dockGlassTint
        edgeColor: Theme.glassEdgeStrong
        animateSheen: true
    }

    HoverHandler {
        id: dockPointer
        onHoveredChanged: {
            root.pointerInside = hovered
            if (!hovered) {
                root.pointerX = -1000
                root.hoveredIndex = -1
            }
        }
        onPointChanged: root.pointerX = point.position.x
    }

    Row {
        id: dockRow
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 5
        spacing: root.slotGap

        Repeater {
            model: root.apps
            delegate: Item {
                id: slot
                width: root.slotWidth
                height: 70

                readonly property bool isOpen: root.activeApps.indexOf(modelData.id) >= 0
                readonly property real centerX: slot.mapToItem(root, slot.width / 2, slot.height / 2).x
                readonly property real distance: Math.abs(root.pointerX - centerX) / Math.max(36, root.slotWidth * 1.12)
                readonly property real influence: root.pointerInside
                    ? Math.exp(-0.72 * distance * distance) : 0
                readonly property real iconSize: root.restingIconSize
                    + (root.maximumIconSize - root.restingIconSize) * influence
                readonly property real lift: 3 + 12 * influence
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
                    scale: itemTap.pressed ? 0.88 : 1

                    Behavior on width {
                        enabled: !Theme.reducedMotion
                        SpringAnimation { spring: 4.8; damping: 0.31; epsilon: 0.2 }
                    }
                    Behavior on height {
                        enabled: !Theme.reducedMotion
                        SpringAnimation { spring: 4.8; damping: 0.31; epsilon: 0.2 }
                    }
                    Behavior on anchors.bottomMargin {
                        enabled: !Theme.reducedMotion
                        SpringAnimation { spring: 4.2; damping: 0.34; epsilon: 0.2 }
                    }
                    Behavior on scale {
                        NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic }
                    }
                }

                // Running state is a quiet macOS-style dot, not a second icon badge.
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 1
                    width: slot.isOpen ? 4 : 0
                    height: 4
                    radius: 2
                    color: Theme.text
                    opacity: slot.isOpen ? 0.94 : 0
                    Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
                }

                // The label floats above the icon with a small spring settle.
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: appArtwork.top
                    anchors.bottomMargin: 7
                    width: tooltipText.implicitWidth + 20
                    height: 26
                    radius: 13
                    color: Theme.tooltipGlassTint
                    border.width: 1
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
                        NumberAnimation { duration: Theme.motionNormal; easing.type: Easing.OutBack; easing.overshoot: 1.05 }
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
            height: 38
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.glassDivider
        }

        Item {
            width: root.slotWidth
            height: 70
            AppIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 7
                width: root.restingIconSize
                height: root.restingIconSize
                source: "../assets/app-icons/search.svg"
                fullArtwork: true
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.spotlightRequested() }
        }

        Item {
            width: root.slotWidth
            height: 70
            AppIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 7
                width: root.restingIconSize
                height: root.restingIconSize
                source: "../assets/app-icons/lock.svg"
                fullArtwork: true
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.promptRequested() }
        }
    }
}
