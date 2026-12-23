// SPDX-License-Identifier: GPL-2.0-only
import QtQuick
import QtQuick.Controls

Dialog {
    id: root
    property string message: ""
    property string confirmText: "Eliminar"
    property var onConfirm: null

    title: "Confirmar"
    modal: true
    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(420, parent.width - 48)

    function ask(text, action) {
        message = text;
        onConfirm = action;
        open();
    }

    contentItem: Label {
        text: root.message
        color: Theme.text
        wrapMode: Text.WordWrap
    }

    footer: DialogButtonBox {
        Button {
            text: "Cancelar"
            DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
        }
        Button {
            text: root.confirmText
            highlighted: true
            DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
        }
    }

    onAccepted: {
        if (onConfirm)
            onConfirm();
        onConfirm = null;
    }
    onRejected: onConfirm = null
}
