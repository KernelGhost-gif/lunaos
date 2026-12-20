// macOS "About This Mac"-inspired About LunaOS Window
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

ColumnLayout {
    id: root
    property var desktop
    anchors.fill: parent
    anchors.margins: 28
    spacing: 14

    Image {
        Layout.alignment: Qt.AlignHCenter
        width: 78
        height: 78
        source: "../assets/lunaos-mark.svg"
        fillMode: Image.PreserveAspectFit
        smooth: true
    }

    Text {
        Layout.alignment: Qt.AlignHCenter
        text: "LunaOS"
        color: Theme.text
        font.family: Theme.uiFont
        font.pixelSize: 28
        font.weight: Font.Bold
    }

    Text {
        Layout.alignment: Qt.AlignHCenter
        text: "Qt 6 / QML Wayland Shell · Prototype 0.1.0"
        color: Theme.textMuted
        font.pixelSize: 12
    }

    GlassPanel {
        Layout.fillWidth: true
        Layout.preferredHeight: infoGrid.implicitHeight + 24
        panelRadius: 13

        GridLayout {
            id: infoGrid
            anchors.fill: parent
            anchors.margins: 12
            columns: 2
            columnSpacing: 16
            rowSpacing: 7

            Text { text: "Active Slot"; color: Theme.textDim; font.pixelSize: 12 }
            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: luna.activeSlot; color: Theme.ok; font.family: Theme.monoFont; font.pixelSize: 11 }
            Text { text: "Posture"; color: Theme.textDim; font.pixelSize: 12 }
            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: luna.kernelPosture; color: Theme.text; font.family: Theme.monoFont; font.pixelSize: 10.5 }
            Text { text: "LSM Stack"; color: Theme.textDim; font.pixelSize: 12 }
            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: luna.lsmStack; color: Theme.text; font.family: Theme.monoFont; font.pixelSize: 10 }
            Text { text: "Shell Privilege"; color: Theme.textDim; font.pixelSize: 12 }
            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Unprivileged (UI never enforces security)"; color: Theme.text; font.pixelSize: 11 }
        }
    }

    Item { Layout.fillHeight: true }

    Text {
        Layout.alignment: Qt.AlignHCenter
        text: "Licensed under GPL-3.0-only · Original LunaOS design"
        color: Theme.textDim
        font.pixelSize: 10.5
    }
}
