// Clean macOS-style Sandboxed Terminal View
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Rectangle {
    id: root
    property var desktop
    color: "#E80B0F19"

    Column {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 8

        Text {
            text: "LunaOS Sandboxed Shell · uid=1000 · domain=lunaos_app_t · seccomp=strict-desktop-v1"
            color: "#6EE7B7"
            font.family: Theme.monoFont
            font.pixelSize: 12
        }
        Text {
            text: "suhith@lunaos ~ % luna-status"
            color: "#F5F7FC"
            font.family: Theme.monoFont
            font.pixelSize: 12.5
        }
        Text {
            text: "  boot slot      : slot-b (verified target)\n  landlock abi   : 5 (enforced)\n  network mode   : none (explicit broker required)\n  active grants  : " + broker.activeGrantCount
            color: "#A8B2C6"
            font.family: Theme.monoFont
            font.pixelSize: 12
            lineHeight: 1.45
        }
        Text {
            text: "suhith@lunaos ~ % ▋"
            color: "#38BDF8"
            font.family: Theme.monoFont
            font.pixelSize: 12.5
        }
    }
}
