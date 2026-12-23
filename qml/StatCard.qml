// SPDX-License-Identifier: GPL-2.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    property string title: ""
    property string value: ""
    property string subtitle: ""

    color: Theme.surface
    radius: Theme.radius
    border.color: Theme.border
    implicitHeight: 104

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.spacing
        spacing: 2

        Label {
            text: root.title
            color: Theme.textMuted
            font.pixelSize: 13
            font.weight: Font.Medium
        }
        Label {
            text: root.value
            color: Theme.text
            font.pixelSize: 28
            font.weight: Font.DemiBold
        }
        Label {
            text: root.subtitle
            color: Theme.textMuted
            font.pixelSize: 12
            visible: text.length > 0
        }
        Item { Layout.fillHeight: true }
    }
}
