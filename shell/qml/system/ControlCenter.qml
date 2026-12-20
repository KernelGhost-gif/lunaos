// Floating Liquid Glass Control Center inspired by the macOS reference.
 // SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import LunaOS

Item {
    id: root
    property bool opened: false
    property Item backdropItem: null
    signal openSettings()

    width: 388
    height: ccCol.implicitHeight + 32
    visible: opacity > 0.01
    opacity: opened ? 1 : 0
    scale: opened ? 1 : 0.94
    transformOrigin: Item.TopRight

    Behavior on opacity { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
    Behavior on scale {
        enabled: !Theme.reducedMotion
        NumberAnimation { duration: Theme.motionNormal; easing.type: Easing.OutBack; easing.overshoot: 1.035 }
    }

    WindowShadow {
        anchors.fill: parent
        z: -2
        shadowRadius: 28
        intensity: 0.92
    }

    LiquidGlass {
        anchors.fill: parent
        z: -1
        backdropItem: root.backdropItem
        cornerRadius: 30
        blurRadius: 2.8
        distortion: 2.0
        tint: Theme.popoverGlassTint
        edgeColor: Theme.glassEdgeStrong
        animateSheen: true
    }

    ColumnLayout {
        id: ccCol
        anchors.fill: parent
        anchors.margins: 16
        spacing: 11

        Row {
            Layout.fillWidth: true
            spacing: 10

            Column {
                width: 168
                spacing: 9
                Repeater {
                    model: [
                        { title: "Wi-Fi", sub: "LunaNet" },
                        { title: "Bluetooth", sub: "On" },
                        { title: "Egress", sub: "Filtered" }
                    ]
                    delegate: Rectangle {
                        width: 168
                        height: 54
                        radius: 27
                        color: Theme.glassTileTint
                        border.color: Theme.glassEdge
                        border.width: 1
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 12
                            spacing: 10
                            Rectangle {
                                width: 38
                                height: 38
                                radius: 19
                                color: Theme.solidGlassTint
                                border.color: Theme.glassEdge
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.title === "Wi-Fi" ? "◉" : modelData.title === "Bluetooth" ? "✦" : "◈"
                                    color: Theme.accent
                                    font.pixelSize: 16
                                    font.weight: Font.Bold
                                }
                            }
                            Column {
                                Layout.fillWidth: true
                                Text {
                                    text: modelData.title
                                    color: Theme.text
                                    font.family: Theme.uiFont
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: modelData.sub
                                    color: Theme.textMuted
                                    font.family: Theme.uiFont
                                    font.pixelSize: 11
                                }
                            }
                        }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                    }
                }
            }

            Column {
                width: 166
                spacing: 10
                Rectangle {
                    width: 166
                    height: 120
                    radius: 25
                    color: Theme.glassTileTint
                    border.color: Theme.glassEdge
                    border.width: 1
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 8
                        Rectangle { width: 34; height: 34; radius: 9; color: Theme.accentSoft }
                        Text {
                            text: "Not Playing"
                            color: Theme.text
                            font.family: Theme.uiFont
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "«"; color: Theme.textMuted; font.pixelSize: 18 }
                            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "▶"; color: Theme.text; font.pixelSize: 18 }
                            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "»"; color: Theme.textMuted; font.pixelSize: 18 }
                        }
                    }
                }
                Row {
                    width: 166
                    spacing: 10
                    Rectangle {
                        width: 78; height: 50; radius: 25
                        color: Theme.glassTileTint; border.color: Theme.glassEdge
                        Text { anchors.centerIn: parent; text: "▤"; color: Theme.text; font.pixelSize: 18 }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: root.openSettings() }
                    }
                    Rectangle {
                        width: 78; height: 50; radius: 25
                        color: Theme.glassTileTint; border.color: Theme.glassEdge
                        Text { anchors.centerIn: parent; text: "❏"; color: Theme.text; font.pixelSize: 17 }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: luna.cycleWallpaper() }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Rectangle {
                width: 58; height: 58; radius: 29
                color: Theme.glassTileTint; border.color: Theme.glassEdge
                Text { anchors.centerIn: parent; text: luna.darkMode ? "◐" : "☀"; color: Theme.text; font.pixelSize: 20 }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: luna.toggleAppearance() }
            }
            Rectangle {
                width: 58; height: 58; radius: 29
                color: Theme.glassTileTint; border.color: Theme.glassEdge
                Text { anchors.centerIn: parent; text: "▭"; color: Theme.text; font.pixelSize: 19 }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: luna.cycleWallpaper() }
            }
            Rectangle {
                Layout.fillWidth: true
                height: 58
                radius: 29
                color: luna.focusMode ? Theme.accentSoft : Theme.glassTileTint
                border.color: Theme.glassEdge
                RowLayout {
                    anchors.centerIn: parent
                    spacing: 10
                    Rectangle {
                        width: 34; height: 34; radius: 17
                        color: "#36FFFFFF"
                        Text { anchors.centerIn: parent; text: "☾"; color: Theme.text; font.pixelSize: 16 }
                    }
                    Text { text: "Focus"; color: Theme.text; font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold }
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: luna.focusMode = !luna.focusMode }
                Behavior on color { ColorAnimation { duration: Theme.motionFast } }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 64
            radius: 24
            color: Theme.glassTileTint
            border.color: Theme.glassEdge
            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 17
                anchors.rightMargin: 17
                anchors.topMargin: 8
                anchors.bottomMargin: 7
                spacing: 0
                Text { text: "Display"; color: Theme.text; font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold }
                Slider {
                    id: brightnessSlider
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    from: 0
                    to: 100
                    value: luna.brightness
                    onMoved: luna.brightness = value
                    background: Rectangle {
                        x: brightnessSlider.leftPadding
                        y: brightnessSlider.topPadding + brightnessSlider.availableHeight / 2 - height / 2
                        width: brightnessSlider.availableWidth
                        height: 5
                        radius: 3
                        color: Theme.glassDivider
                        Rectangle {
                            width: brightnessSlider.visualPosition * parent.width
                            height: parent.height
                            radius: parent.radius
                            color: Theme.accent
                        }
                    }
                    handle: Rectangle {
                        x: brightnessSlider.leftPadding + brightnessSlider.visualPosition * (brightnessSlider.availableWidth - width)
                        y: brightnessSlider.topPadding + brightnessSlider.availableHeight / 2 - height / 2
                        width: 21; height: 21; radius: 11
                        color: Theme.solidGlassTint
                        border.color: Theme.glassEdgeStrong
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 64
            radius: 24
            color: Theme.glassTileTint
            border.color: Theme.glassEdge
            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 17
                anchors.rightMargin: 17
                anchors.topMargin: 8
                anchors.bottomMargin: 7
                spacing: 0
                Text { text: "Sound"; color: Theme.text; font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold }
                Slider {
                    id: volumeSlider
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    from: 0
                    to: 100
                    value: luna.volume
                    onMoved: luna.volume = value
                    background: Rectangle {
                        x: volumeSlider.leftPadding
                        y: volumeSlider.topPadding + volumeSlider.availableHeight / 2 - height / 2
                        width: volumeSlider.availableWidth
                        height: 5
                        radius: 3
                        color: Theme.glassDivider
                        Rectangle {
                            width: volumeSlider.visualPosition * parent.width
                            height: parent.height
                            radius: parent.radius
                            color: Theme.accent
                        }
                    }
                    handle: Rectangle {
                        x: volumeSlider.leftPadding + volumeSlider.visualPosition * (volumeSlider.availableWidth - width)
                        y: volumeSlider.topPadding + volumeSlider.availableHeight / 2 - height / 2
                        width: 21; height: 21; radius: 11
                        color: Theme.solidGlassTint
                        border.color: Theme.glassEdgeStrong
                    }
                }
            }
        }

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: 118
            height: 29
            radius: 15
            color: Theme.glassTileTint
            border.color: Theme.glassEdge
            Text {
                anchors.centerIn: parent
                text: "Edit Controls"
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 12
                font.weight: Font.Medium
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.openSettings() }
        }
    }
}
