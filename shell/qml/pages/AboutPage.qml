// Calm, Understated About LunaOS Card
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

ColumnLayout {
    id: root
    property var desktop
    anchors.fill: parent
    anchors.margins: 28
    spacing: 12

    Item { Layout.preferredHeight: 8 }

    AppIcon {
        Layout.alignment: Qt.AlignHCenter
        width: 88
        height: 88
        source: "../assets/app-icons/about.svg"
        fullArtwork: true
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
        text: "Version 0.1"
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 13
    }

    Item { Layout.preferredHeight: 6 }

    GlassPanel {
        Layout.fillWidth: true
        Layout.preferredHeight: infoGrid.implicitHeight + 24
        panelRadius: 12

        GridLayout {
            id: infoGrid
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            anchors.topMargin: 12
            anchors.bottomMargin: 12
            columns: 2
            columnSpacing: 16
            rowSpacing: 8

            Text { text: "Display"; color: Theme.textDim; font.pixelSize: 12 }
            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; text: "Wayland"; color: Theme.text; font.pixelSize: 12; font.weight: Font.Medium }

            Text { text: "Shell"; color: Theme.textDim; font.pixelSize: 12 }
            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; text: "Qt 6 / QML"; color: Theme.text; font.pixelSize: 12; font.weight: Font.Medium }

            Text { text: "License"; color: Theme.textDim; font.pixelSize: 12 }
            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; text: "GPL-3.0"; color: Theme.text; font.pixelSize: 12; font.weight: Font.Medium }
        }
    }

    Item { Layout.fillHeight: true }
}
