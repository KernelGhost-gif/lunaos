// macOS-style Control Center Popover
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

GlassPanel {
    id: root
    property bool opened: false
    signal openSettings()

    width: 316
    height: contentCol.implicitHeight + 28
    elevated: true
    panelRadius: 18
    visible: opacity > 0.01
    opacity: opened ? 1 : 0
    scale: opened ? 1 : 0.96
    transformOrigin: Item.TopRight

    Behavior on opacity { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }

    ColumnLayout {
        id: contentCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // Left connectivity cluster
            GlassPanel {
                Layout.fillWidth: true
                Layout.preferredHeight: 112
                panelRadius: 13

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 11
                    spacing: 8

                    RowLayout {
                        spacing: 9
                        Rectangle {
                            width: 28; height: 28; radius: 14; color: Theme.accent
                            Image { anchors.centerIn: parent; width: 14; height: 14; source: "image://lunaos-icons/wifi" }
                        }
                        Column {
                            Text { text: "Wi-Fi"; color: Theme.text; font.pixelSize: 12; font.weight: Font.DemiBold }
                            Text { text: "Brokered"; color: Theme.textMuted; font.pixelSize: 10 }
                        }
                    }

                    RowLayout {
                        spacing: 9
                        Rectangle {
                            width: 28; height: 28; radius: 14; color: Theme.ok
                            Image { anchors.centerIn: parent; width: 14; height: 14; source: "image://lunaos-icons/shield" }
                        }
                        Column {
                            Text { text: "Egress Guard"; color: Theme.text; font.pixelSize: 12; font.weight: Font.DemiBold }
                            Text { text: "Default Deny"; color: Theme.textMuted; font.pixelSize: 10 }
                        }
                    }
                }
            }

            // Right appearance + focus cluster
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                GlassPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 52
                    panelRadius: 13
                    color: luna.darkMode ? Theme.accentSoft : Theme.cardBg

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 11
                        anchors.rightMargin: 11
                        spacing: 9
                        Rectangle {
                            width: 26; height: 26; radius: 13; color: luna.darkMode ? Theme.accent : Theme.controlBg
                            Text { anchors.centerIn: parent; text: luna.darkMode ? "☾" : "☀"; color: Theme.text; font.pixelSize: 13 }
                        }
                        Column {
                            Text { text: luna.darkMode ? "Dark" : "Light"; color: Theme.text; font.pixelSize: 12; font.weight: Font.DemiBold }
                            Text { text: "Appearance"; color: Theme.textMuted; font.pixelSize: 10 }
                        }
                    }
                    TapHandler { onTapped: luna.toggleAppearance() }
                }

                GlassPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 52
                    panelRadius: 13
                    color: luna.focusMode ? Theme.vmPurpleSoft : Theme.cardBg

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 11
                        anchors.rightMargin: 11
                        spacing: 9
                        Rectangle {
                            width: 26; height: 26; radius: 13; color: luna.focusMode ? Theme.vmPurple : Theme.controlBg
                            Image { anchors.centerIn: parent; width: 13; height: 13; source: "image://lunaos-icons/lock" }
                        }
                        Column {
                            Text { text: "Focus"; color: Theme.text; font.pixelSize: 12; font.weight: Font.DemiBold }
                            Text { text: luna.focusMode ? "On" : "Off"; color: Theme.textMuted; font.pixelSize: 10 }
                        }
                    }
                    TapHandler { onTapped: luna.focusMode = !luna.focusMode }
                }
            }
        }

        // Display brightness bar
        GlassPanel {
            Layout.fillWidth: true
            Layout.preferredHeight: 54
            panelRadius: 13

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "Display"; color: Theme.text; font.pixelSize: 11; font.weight: Font.DemiBold }
                    Item { Layout.fillWidth: true }
                    Text { text: luna.brightness + "%"; color: Theme.textMuted; font.pixelSize: 10; font.family: Theme.monoFont }
                }
                Rectangle {
                    Layout.fillWidth: true
                    height: 8
                    radius: 4
                    color: Theme.controlBg
                    Rectangle {
                        height: parent.height
                        width: parent.width * (luna.brightness / 100.0)
                        radius: 4
                        color: Theme.text
                    }
                }
            }
        }

        // Wallpaper cycle & Settings shortcut
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            GlassPanel {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                panelRadius: 10
                Text {
                    anchors.centerIn: parent
                    text: "Cycle Wallpaper"
                    color: Theme.text
                    font.pixelSize: 11.5
                    font.weight: Font.Medium
                }
                TapHandler { onTapped: luna.cycleWallpaper() }
            }

            GlassPanel {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                panelRadius: 10
                Text {
                    anchors.centerIn: parent
                    text: "System Settings"
                    color: Theme.accent
                    font.pixelSize: 11.5
                    font.weight: Font.DemiBold
                }
                TapHandler { onTapped: root.openSettings() }
            }
        }
    }
}
