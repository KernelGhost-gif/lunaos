// LunaOS Privacy & Security Center (macOS System Settings-style sidebar)
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import LunaOS

Item {
    id: root
    property var desktop
    property string activeSection: "grants" // grants, egress, sandboxes, audit

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // Translucent left sidebar
        Rectangle {
            Layout.preferredWidth: 214
            Layout.fillHeight: true
            color: Theme.sidebarBg

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 4

                Text {
                    text: "PRIVACY & SECURITY"
                    font.family: Theme.uiFont
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: Theme.textDim
                    leftPadding: 10
                    bottomPadding: 4
                }

                Repeater {
                    model: [
                        { id: "grants", label: "Active Grants", icon: "lock" },
                        { id: "egress", label: "Network Egress", icon: "wifi" },
                        { id: "sandboxes", label: "Sandboxes", icon: "shield" },
                        { id: "audit", label: "Audit Log", icon: "terminal" }
                    ]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 34
                        radius: 8
                        color: root.activeSection === modelData.id ? Theme.accentSoft : (navHover.hovered ? Theme.controlBg : "transparent")

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 9

                            Image {
                                width: 14
                                height: 14
                                source: "image://lunaos-icons/" + modelData.icon
                                smooth: true
                            }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.label
                                font.family: Theme.uiFont
                                font.pixelSize: 12.5
                                font.weight: root.activeSection === modelData.id ? Font.DemiBold : Font.Medium
                                color: root.activeSection === modelData.id ? Theme.accent : Theme.text
                            }
                        }

                        HoverHandler { id: navHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: root.activeSection = modelData.id }
                    }
                }

                Item { Layout.fillHeight: true }

                GlassPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 68
                    panelRadius: 11

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 3
                        Text { text: "Kernel Posture"; color: Theme.ok; font.pixelSize: 11; font.weight: Font.Bold }
                        Text {
                            Layout.fillWidth: true
                            text: "SELinux · Landlock ABI 5 · seccomp strict-desktop-v1"
                            color: Theme.textMuted
                            font.pixelSize: 10
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 1
                color: Theme.border
            }
        }

        // Main content area
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: contentCol.implicitHeight + 40
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            ColumnLayout {
                id: contentCol
                width: parent.width - 40
                x: 20
                y: 18
                spacing: 14

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: root.activeSection === "grants" ? "Active Capability Grants"
                                 : root.activeSection === "egress" ? "Network Egress Rules"
                                 : root.activeSection === "sandboxes" ? "App Sandbox Instances"
                                 : "Broker Audit Log"
                            font.family: Theme.uiFont
                            font.pixelSize: 20
                            font.weight: Font.Bold
                            color: Theme.text
                        }
                        Text {
                            text: root.activeSection === "grants" ? "Revoking closes the broker-proxied channel immediately (sample data)."
                                 : root.activeSection === "egress" ? "Exact-host, exact-port, IP-pinned policy modeled on luna-egressd."
                                 : root.activeSection === "sandboxes" ? "One app, one UID, one cgroup v2, no silent tier downgrade."
                                 : "Append-only view of grant, denial, revocation, and egress events."
                            font.family: Theme.uiFont
                            font.pixelSize: 12
                            color: Theme.textMuted
                        }
                    }

                    Rectangle {
                        visible: root.activeSection === "grants"
                        width: 118
                        height: 30
                        radius: 8
                        color: Theme.accent
                        Text {
                            anchors.centerIn: parent
                            text: "Test Prompt"
                            color: "#FFFFFF"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: { if (root.desktop) root.desktop.promptOpen = true } }
                    }
                }

                // GRANTS LIST
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.activeSection === "grants"
                    spacing: 8

                    Repeater {
                        model: broker
                        delegate: GlassPanel {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 68
                            panelRadius: Theme.cardRadius
                            opacity: model.status === "Revoked" ? 0.62 : 1.0

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 12

                                AppIcon {
                                    width: 38
                                    height: 38
                                    source: model.resourceKind === "microphone" || model.resourceKind === "screen"
                                        ? "../assets/icons/camera.svg"
                                        : model.resourceKind === "file" ? "../assets/icons/folder.svg"
                                        : "../assets/icons/lock.svg"
                                    backgroundColor: model.tier === "microvm" ? "#0A84FF" : "#30D158"
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    RowLayout {
                                        spacing: 6
                                        Text { text: model.appName; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                                        StatusPill { text: model.tier; tone: model.tier === "microvm" ? "vm" : "accent" }
                                        StatusPill { text: model.verified ? "Verified" : "Unverified"; tone: model.verified ? "ok" : "warn" }
                                        StatusPill { visible: model.capturing && model.status === "Active"; text: "Live"; tone: "warn" }
                                    }

                                    Text {
                                        text: model.resource
                                        color: Theme.textMuted
                                        font.pixelSize: 11.5
                                    }
                                    Text {
                                        text: model.appId + " · " + model.digest + " · " + model.scope + " · pid " + model.pid
                                        color: Theme.textDim
                                        font.family: Theme.monoFont
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }

                                Rectangle {
                                    visible: model.status === "Active"
                                    width: 68
                                    height: 28
                                    radius: 7
                                    color: Theme.dangerSoft
                                    border.color: Theme.danger
                                    border.width: 0.8
                                    Text { anchors.centerIn: parent; text: "Revoke"; color: Theme.danger; font.pixelSize: 11.5; font.weight: Font.DemiBold }
                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: broker.revokeGrant(model.grantId) }
                                }

                                StatusPill {
                                    visible: model.status !== "Active"
                                    text: model.status
                                    tone: "danger"
                                }
                            }
                        }
                    }
                }

                // EGRESS RULES
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.activeSection === "egress"
                    spacing: 8

                    Repeater {
                        model: broker.egressRules
                        delegate: GlassPanel {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 58
                            panelRadius: Theme.cardRadius

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 12

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text { text: modelData.app; color: Theme.text; font.family: Theme.monoFont; font.pixelSize: 12; font.weight: Font.DemiBold }
                                    Text { text: modelData.endpoint + " · " + modelData.pin; color: Theme.textMuted; font.pixelSize: 11 }
                                }
                                StatusPill { text: modelData.allowed ? "Allowlisted" : "Denied"; tone: modelData.allowed ? "ok" : "danger" }
                            }
                        }
                    }
                }

                // SANDBOXES
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.activeSection === "sandboxes"
                    spacing: 8

                    Repeater {
                        model: broker.sandboxes
                        delegate: GlassPanel {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 84
                            panelRadius: Theme.cardRadius

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: modelData.name; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                                    Text { text: modelData.appId; color: Theme.textDim; font.family: Theme.monoFont; font.pixelSize: 10.5 }
                                    Item { Layout.fillWidth: true }
                                    StatusPill { text: modelData.tier; tone: modelData.tier === "microvm" ? "vm" : "accent" }
                                }

                                Text {
                                    text: "SELinux: " + modelData.domain + "  ·  seccomp: " + modelData.seccomp + "  ·  Landlock: " + modelData.landlock + "  ·  net: " + modelData.net
                                    color: Theme.textMuted
                                    font.family: Theme.monoFont
                                    font.pixelSize: 10.5
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10
                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 5
                                        radius: 3
                                        color: Theme.controlBg
                                        Rectangle {
                                            height: parent.height
                                            width: parent.width * modelData.memRatio
                                            radius: 3
                                            color: Theme.accent
                                        }
                                    }
                                    Text { text: modelData.mem; color: Theme.textDim; font.family: Theme.monoFont; font.pixelSize: 10 }
                                }
                            }
                        }
                    }
                }

                // AUDIT LOG
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.activeSection === "audit"
                    spacing: 6

                    Repeater {
                        model: broker.auditEvents
                        delegate: GlassPanel {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 54
                            panelRadius: 10

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 2
                                RowLayout {
                                    Layout.fillWidth: true
                                    StatusPill { text: modelData.event; tone: modelData.tone }
                                    Item { Layout.fillWidth: true }
                                    Text { text: modelData.time; color: Theme.textDim; font.family: Theme.monoFont; font.pixelSize: 10 }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.detail
                                    color: Theme.textMuted
                                    font.family: Theme.monoFont
                                    font.pixelSize: 10.5
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
