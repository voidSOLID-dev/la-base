// SPDX-License-Identifier: GPL-2.0-only
import QtQuick
import QtQuick.Controls

Dialog {
    id: root
    property string message: ""

    title: "No se pudo completar la operación"
    modal: true
    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(440, parent.width - 48)
    standardButtons: Dialog.Ok

    function show(text) {
        message = text;
        open();
    }

    contentItem: Label {
        text: root.message
        color: Theme.text
        wrapMode: Text.WordWrap
    }
}
