// Calm, Understated Privacy Preferences Window (zero jargon, generous spacing)
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import LunaOS

Item {
    id: root
    property var desktop
    property string activeSection: "permissions" // permissions, network, activity

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // Soft translucent sidebar
        Rectangle {
            Layout.preferredWidth: 196
            Layout.fillHeight: true
            color: Theme.sidebarBg

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 3

                Repeater {
                    model: [
                        { id: "permissions", label: "Permissions", icon: "../assets/app-icons/privacy.svg" },
                        { id: "network", label: "Network", icon: "../assets/app-icons/search.svg" },
                        { id: "activity", label: "Activity", icon: "../assets/app-icons/terminal.svg" }
                    ]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 36
                        radius: 9
                        color: root.activeSection === modelData.id ? Theme.accentSoft : (navHover.hovered ? Theme.controlBg : "transparent")
                        Behavior on color { ColorAnimation { duration: Theme.motionFast } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 9
                            spacing: 10

                            AppIcon {
                                width: 20
                                height: 20
                                source: modelData.icon
                                fullArtwork: true
                            }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.label
                                font.family: Theme.uiFont
                                font.pixelSize: 13
                                font.weight: root.activeSection === modelData.id ? Font.DemiBold : Font.Normal
                                color: Theme.text
                            }
                        }

                        HoverHandler { id: navHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: root.activeSection = modelData.id }
                    }
                }

                Item { Layout.fillHeight: true }
            }

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 1
                color: Theme.border
                opacity: 0.65
            }
        }

        // Spacious main content
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: contentCol.implicitHeight + 44
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            ColumnLayout {
                id: contentCol
                width: parent.width - 48
                x: 24
                y: 22
                spacing: 16

                // Clean, uncrowded header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Text {
                            text: root.activeSection === "permissions" ? "Permissions"
                                 : root.activeSection === "network" ? "Network"
                                 : "Activity"
                            font.family: Theme.uiFont
                            font.pixelSize: 22
                            font.weight: Font.Bold
                            color: Theme.text
                        }
                        Text {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            text: root.activeSection === "permissions"
                                ? "Apps that currently have access to your devices or files."
                                : root.activeSection === "network"
                                ? "Apps only connect to addresses they have permission to reach."
                                : "Recent permission and connection events."
                            font.family: Theme.uiFont
                            font.pixelSize: 13
                            color: Theme.textMuted
                        }
                    }

                    Rectangle {
                        visible: root.activeSection === "permissions"
                        Layout.alignment: Qt.AlignVCenter
                        width: 108
                        height: 30
                        radius: 8
                        color: reqHover.hovered ? Qt.lighter(Theme.accent, 1.12) : Theme.accent
                        Behavior on color { ColorAnimation { duration: Theme.motionFast } }
                        Text {
                            anchors.centerIn: parent
                            text: "New Request"
                            color: "#FFFFFF"
                            font.family: Theme.uiFont
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                        HoverHandler { id: reqHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: { if (root.desktop) root.desktop.promptOpen = true } }
                    }
                }

                // PERMISSIONS (calm grouped list like macOS System Settings)
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: grantCol.implicitHeight
                    visible: root.activeSection === "permissions"
                    panelRadius: 13

                    ColumnLayout {
                        id: grantCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: 0

                        Repeater {
                            model: broker
                            delegate: Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 68

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 14
                                    spacing: 13

                                    AppIcon {
                                        width: 38
                                        height: 38
                                        fullArtwork: true
                                        source: model.resourceKind === "microphone"
                                            ? "../assets/app-icons/music.svg"
                                            : model.resourceKind === "screen"
                                            ? "../assets/app-icons/photos.svg"
                                            : model.resourceKind === "file"
                                            ? "../assets/app-icons/files.svg"
                                            : model.resourceKind === "clipboard"
                                            ? "../assets/app-icons/notes.svg"
                                            : "../assets/app-icons/lock.svg"
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        RowLayout {
                                            spacing: 7
                                            Text {
                                                text: model.appName
                                                color: Theme.text
                                                font.family: Theme.uiFont
                                                font.pixelSize: 13
                                                font.weight: Font.DemiBold
                                            }
                                            Rectangle {
                                                visible: model.capturing && model.status === "Active"
                                                width: 7; height: 7; radius: 3.5
                                                color: "#FF9F0A"
                                            }
                                        }

                                        Text {
                                            text: model.resource
                                            color: Theme.textMuted
                                            font.family: Theme.uiFont
                                            font.pixelSize: 12
                                        }
                                    }

                                    Text {
                                        Layout.preferredWidth: 82
                                        horizontalAlignment: Text.AlignRight
                                        visible: model.status === "Active"
                                        text: model.scope === "Once" ? "Once" : "This session"
                                        color: Theme.textDim
                                        font.family: Theme.uiFont
                                        font.pixelSize: 11
                                    }

                                    Rectangle {
                                        visible: model.status === "Active"
                                        Layout.preferredWidth: 66
                                        height: 27
                                        radius: 7
                                        color: stopHover.hovered ? Theme.danger : Theme.controlBg
                                        Behavior on color { ColorAnimation { duration: Theme.motionFast } }
                                        Text {
                                            anchors.centerIn: parent
                                            text: model.capturing ? "Stop" : "Remove"
                                            color: stopHover.hovered ? "#FFFFFF" : Theme.text
                                            font.family: Theme.uiFont
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                        }
                                        HoverHandler { id: stopHover; cursorShape: Qt.PointingHandCursor }
                                        TapHandler { onTapped: broker.revokeGrant(model.grantId) }
                                    }

                                    Item {
                                        visible: model.status !== "Active"
                                        Layout.preferredWidth: 66
                                        height: 27
                                        Text {
                                            anchors.centerIn: parent
                                            text: "Off"
                                            color: Theme.textDim
                                            font.family: Theme.uiFont
                                            font.pixelSize: 12
                                        }
                                    }
                                }

                                // Subtle row hairline
                                Rectangle {
                                    visible: index < broker.rowCount() - 1
                                    anchors.left: parent.left
                                    anchors.leftMargin: 65
                                    anchors.right: parent.right
                                    anchors.rightMargin: 14
                                    anchors.bottom: parent.bottom
                                    height: 1
                                    color: Theme.border
                                    opacity: 0.6
                                }
                            }
                        }
                    }
                }

                // NETWORK
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: netCol.implicitHeight
                    visible: root.activeSection === "network"
                    panelRadius: 13

                    ColumnLayout {
                        id: netCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: 0

                        Repeater {
                            model: broker.egressRules
                            delegate: Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 58

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 16
                                    anchors.rightMargin: 16
                                    spacing: 12

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text { text: modelData.app; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                                        Text { text: modelData.endpoint; color: Theme.textMuted; font.pixelSize: 12 }
                                    }
                                    StatusPill { text: modelData.allowed ? "Allowed" : "Offline"; tone: modelData.allowed ? "ok" : "neutral" }
                                }
                            }
                        }
                    }
                }

                // ACTIVITY
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: actCol.implicitHeight
                    visible: root.activeSection === "activity"
                    panelRadius: 13

                    ColumnLayout {
                        id: actCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: 0

                        Repeater {
                            model: broker.auditEvents
                            delegate: Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 56

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 16
                                    anchors.rightMargin: 16
                                    spacing: 12

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text { text: modelData.event; color: Theme.text; font.pixelSize: 12; font.weight: Font.DemiBold }
                                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.detail; color: Theme.textMuted; font.pixelSize: 11 }
                                    }
                                    Text { text: modelData.time; color: Theme.textDim; font.family: Theme.monoFont; font.pixelSize: 11 }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
