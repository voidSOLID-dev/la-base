// SPDX-License-Identifier: GPL-2.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    property string title: ""
    property string message: ""

    spacing: 6

    Label {
        Layout.alignment: Qt.AlignHCenter
        text: parent.title
        color: Theme.text
        font.pixelSize: 16
        font.weight: Font.DemiBold
    }
    Label {
        Layout.alignment: Qt.AlignHCenter
        Layout.maximumWidth: 380
        text: parent.message
        color: Theme.textMuted
        font.pixelSize: 13
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
    }
}
