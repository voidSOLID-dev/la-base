// SPDX-License-Identifier: GPL-2.0-only
import QtQuick
import QtQuick.Controls

Rectangle {
    id: root
    property string status: ""

    readonly property var colors: Theme.statusColors(status)
    color: colors.bg
    radius: height / 2
    implicitWidth: label.implicitWidth + 20
    implicitHeight: 24

    Label {
        id: label
        anchors.centerIn: parent
        text: root.status
        color: root.colors.fg
        font.pixelSize: 12
        font.weight: Font.Medium
    }
}
