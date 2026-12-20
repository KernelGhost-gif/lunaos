// Desktop Widgets — Calendar, Weather, and Featured Photo (matches reference layout)
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

Column {
    id: root
    spacing: 14

    readonly property int todayDay: new Date().getDate()
    readonly property string monthLabel: new Date().toLocaleDateString(Qt.locale("en_US"), "MMMM").toUpperCase()
    readonly property int firstWeekday: {
        const d = new Date()
        return new Date(d.getFullYear(), d.getMonth(), 1).getDay()
    }
    readonly property int daysInMonth: {
        const d = new Date()
        return new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate()
    }

    // Top row: Calendar + Weather
    Row {
        spacing: 14

        // Crisp white Calendar widget
        Rectangle {
            width: 158
            height: 158
            radius: 22
            color: "#F2FFFFFF"
            border.color: "#40FFFFFF"
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 13
                spacing: 4

                Text {
                    text: root.monthLabel
                    color: "#FF3B30"
                    font.family: Theme.uiFont
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 7
                    rowSpacing: 3
                    columnSpacing: 2

                    Repeater {
                        model: ["S", "M", "T", "W", "T", "F", "S"]
                        delegate: Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData
                            color: "#8E8E93"
                            font.family: Theme.uiFont
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                        }
                    }

                    Repeater {
                        model: 35
                        delegate: Item {
                            readonly property int dayNum: index - root.firstWeekday + 1
                            readonly property bool valid: dayNum >= 1 && dayNum <= root.daysInMonth
                            readonly property bool isToday: valid && dayNum === root.todayDay
                            Layout.fillWidth: true
                            Layout.preferredHeight: 16

                            Rectangle {
                                anchors.centerIn: parent
                                width: 17; height: 17; radius: 9
                                color: "#FF3B30"
                                visible: isToday
                            }
                            Text {
                                anchors.centerIn: parent
                                text: valid ? String(dayNum) : ""
                                color: isToday ? "#FFFFFF" : "#1C1C1E"
                                font.family: Theme.uiFont
                                font.pixelSize: 9
                                font.weight: isToday ? Font.Bold : Font.Medium
                            }
                        }
                    }
                }
            }
        }

        // Translucent sky-blue Weather widget
        Rectangle {
            width: 158
            height: 158
            radius: 22
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#D63B8FE8" }
                GradientStop { position: 1.0; color: "#D62165B8" }
            }
            border.color: "#44FFFFFF"
            border.width: 1

            Column {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 2

                Text { text: "San Francisco"; color: "#FFFFFF"; font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold }
                Text { text: "69°"; color: "#FFFFFF"; font.family: Theme.uiFont; font.pixelSize: 42; font.weight: Font.Light }

                Item { width: 1; height: 14 }

                Rectangle { width: 13; height: 13; radius: 7; color: "#FFD60A" }
                Text { text: "Sunny"; color: "#F2FFFFFF"; font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.Medium }
                Text { text: "H:75°  L:58°"; color: "#D9FFFFFF"; font.family: Theme.uiFont; font.pixelSize: 11 }
            }
        }
    }

    // Featured Photo widget (Golden Gate Sunrise)
    Rectangle {
        width: 330
        height: 136
        radius: 22
        clip: true
        border.color: "#44FFFFFF"
        border.width: 1

        Image {
            anchors.fill: parent
            source: "../assets/wallpapers/golden-gate-sunrise.jpg"
            fillMode: Image.PreserveAspectCrop
            asynchronous: false
            smooth: true
            mipmap: true
        }
    }
}
