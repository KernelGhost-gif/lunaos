// macOS System Settings-style Appearance & Accessibility Pane
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

ColumnLayout {
    id: root
    property var desktop
    anchors.fill: parent
    anchors.margins: 24
    spacing: 18

    Text { text: "Appearance & Accessibility"; color: Theme.text; font.pixelSize: 22; font.weight: Font.Bold }

    GlassPanel {
        Layout.fillWidth: true
        Layout.preferredHeight: 84
        panelRadius: 13

        RowLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 14

            Column {
                Layout.fillWidth: true
                Text { text: "Theme Mode"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                Text { text: "Switch between dark translucent glass and light frosted surfaces"; color: Theme.textMuted; font.pixelSize: 11.5 }
            }

            Repeater {
                model: [{ label: "Dark", dark: true }, { label: "Light", dark: false }]
                delegate: Rectangle {
                    width: 82; height: 32; radius: 8
                    color: luna.darkMode === modelData.dark ? Theme.accent : Theme.controlBg
                    Text { anchors.centerIn: parent; text: modelData.label; color: luna.darkMode === modelData.dark ? "#FFFFFF" : Theme.text; font.pixelSize: 12; font.weight: Font.DemiBold }
                    TapHandler { onTapped: luna.darkMode = modelData.dark }
                }
            }
        }
    }

    GlassPanel {
        Layout.fillWidth: true
        Layout.preferredHeight: 84
        panelRadius: 13

        RowLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            Column {
                Layout.fillWidth: true
                Text { text: "Accent Color"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                Text { text: "System highlight across windows, focus rings, and selections"; color: Theme.textMuted; font.pixelSize: 11.5 }
            }

            Repeater {
                model: ["#0A84FF", "#32ADE6", "#5E5CE6", "#30D158"]
                delegate: Rectangle {
                    width: 24; height: 24; radius: 12
                    color: modelData
                    border.width: luna.accentIndex === index ? 2 : 0
                    border.color: Theme.text
                    TapHandler { onTapped: luna.accentIndex = index }
                }
            }
        }
    }

    GlassPanel {
        Layout.fillWidth: true
        Layout.preferredHeight: 116
        panelRadius: 13

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 8
            Text { text: "Desktop Wallpaper"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Repeater {
                    model: ["Midnight Tide", "Lunar Horizon", "Silver Mist"]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 46
                        radius: 10
                        color: luna.wallpaperIndex === index ? Theme.accentSoft : Theme.controlBg
                        border.color: luna.wallpaperIndex === index ? Theme.accent : Theme.border
                        Text { anchors.centerIn: parent; text: modelData; color: Theme.text; font.pixelSize: 12; font.weight: Font.Medium }
                        TapHandler { onTapped: luna.wallpaperIndex = index }
                    }
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 12

        GlassPanel {
            Layout.fillWidth: true
            Layout.preferredHeight: 54
            panelRadius: 12
            RowLayout {
                anchors.fill: parent
                anchors.margins: 14
                Text { Layout.fillWidth: true; text: "Reduced Transparency"; color: Theme.text; font.pixelSize: 12.5; font.weight: Font.Medium }
                StatusPill { text: luna.reducedTransparency ? "On" : "Off"; tone: luna.reducedTransparency ? "accent" : "neutral" }
            }
            TapHandler { onTapped: luna.reducedTransparency = !luna.reducedTransparency }
        }

        GlassPanel {
            Layout.fillWidth: true
            Layout.preferredHeight: 54
            panelRadius: 12
            RowLayout {
                anchors.fill: parent
                anchors.margins: 14
                Text { Layout.fillWidth: true; text: "Reduced Motion"; color: Theme.text; font.pixelSize: 12.5; font.weight: Font.Medium }
                StatusPill { text: luna.reducedMotion ? "On" : "Off"; tone: luna.reducedMotion ? "accent" : "neutral" }
            }
            TapHandler { onTapped: luna.reducedMotion = !luna.reducedMotion }
        }
    }

    Item { Layout.fillHeight: true }
}
