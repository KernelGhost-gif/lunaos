// macOS Finder-style Scoped Files Window
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

RowLayout {
    id: root
    property var desktop
    property string activePlace: "Documents"
    spacing: 0

    Rectangle {
        Layout.preferredWidth: 190
        Layout.fillHeight: true
        color: Theme.sidebarBg

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 3

            Text { text: "FAVORITES"; color: Theme.textDim; font.pixelSize: 10; font.weight: Font.Bold; leftPadding: 10; bottomPadding: 4 }

            Repeater {
                model: ["Recents", "Desktop", "Documents", "Downloads", "Projects"]
                delegate: Rectangle {
                    Layout.fillWidth: true
                    height: 30
                    radius: 7
                    color: root.activePlace === modelData ? Theme.accentSoft : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        spacing: 8
                        Image { width: 14; height: 14; source: "image://lunaos-icons/folder"; smooth: true }
                        Text { text: modelData; color: root.activePlace === modelData ? Theme.accent : Theme.text; font.pixelSize: 12.5; font.weight: Font.Medium }
                    }
                    TapHandler { onTapped: root.activePlace = modelData }
                }
            }

            Item { Layout.fillHeight: true }
            StatusPill { text: "Broker-Scoped"; tone: "ok" }
        }

        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 1
            color: Theme.border
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14

            Text { text: root.activePlace; color: Theme.text; font.pixelSize: 20; font.weight: Font.Bold }
            Text { text: "No app receives ambient home-directory access. Files are shared as explicit proxied descriptors."; color: Theme.textMuted; font.pixelSize: 12 }

            GridLayout {
                Layout.fillWidth: true
                columns: 4
                columnSpacing: 16
                rowSpacing: 16

                Repeater {
                    model: [
                        { name: "roadmap.md", kind: "Markdown" },
                        { name: "threat-model.pdf", kind: "Document" },
                        { name: "keys-backup", kind: "Folder" },
                        { name: "releases", kind: "Folder" }
                    ]
                    delegate: GlassPanel {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 110
                        panelRadius: 12

                        Column {
                            anchors.centerIn: parent
                            spacing: 6
                            AppIcon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 42
                                height: 42
                                source: "../assets/icons/folder.svg"
                                backgroundColor: "#0A84FF"
                            }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.name; color: Theme.text; font.pixelSize: 12; font.weight: Font.Medium }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.kind; color: Theme.textDim; font.pixelSize: 10 }
                        }
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }
}
