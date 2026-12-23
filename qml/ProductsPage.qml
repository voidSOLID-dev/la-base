// SPDX-License-Identifier: GPL-2.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    property int selectedId: -1
    property string searchText: ""

    readonly property var filtered: {
        const query = searchText.trim().toLowerCase();
        return store.products.filter(function (p) {
            return query.length === 0
                || p.name.toLowerCase().includes(query)
                || p.sku.toLowerCase().includes(query)
                || p.category.toLowerCase().includes(query);
        });
    }
    readonly property var selected: {
        const list = store.products;
        for (let i = 0; i < list.length; ++i)
            if (list[i].id === selectedId)
                return list[i];
        return null;
    }

    function openForm(product) {
        form.editingId = product ? product.id : 0;
        skuField.text = product ? product.sku : "";
        nameField.text = product ? product.name : "";
        categoryField.text = product ? product.category : "";
        descriptionField.text = product ? product.description : "";
        priceField.text = product ? Number(product.price).toFixed(2) : "";
        stockSpin.value = product ? product.stock : 0;
        formError.text = "";
        form.open();
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: Theme.spacing

        // ---------------------------------------------------------- maestro
        Rectangle {
            Layout.preferredWidth: 420
            Layout.fillHeight: true
            color: Theme.surface
            radius: Theme.radius
            border.color: Theme.border

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spacing
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    TextField {
                        Layout.fillWidth: true
                        placeholderText: "Buscar por nombre, SKU o categoría…"
                        onTextChanged: root.searchText = text
                    }
                    Button {
                        text: "Nuevo"
                        highlighted: true
                        onClicked: root.openForm(null)
                    }
                }

                EmptyState {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.filtered.length === 0
                    title: store.products.length === 0 ? "Sin productos todavía" : "Sin resultados"
                    message: store.products.length === 0
                        ? "Añade tu primer producto con el botón Nuevo."
                        : "Ningún producto coincide con la búsqueda."
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.filtered.length > 0
                    clip: true
                    spacing: 4
                    model: root.filtered
                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width
                        height: 62
                        radius: 8
                        color: root.selectedId === modelData.id ? Theme.infoSurface : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Label {
                                    text: modelData.name
                                    color: Theme.text
                                    font.pixelSize: 15
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Label {
                                    text: modelData.sku + " · " + modelData.category
                                          + " · Stock: " + modelData.stock
                                    color: modelData.stock <= 10 ? Theme.warning : Theme.textMuted
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }
                            Label {
                                text: store.formatMoney(modelData.price)
                                color: Theme.text
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectedId = modelData.id
                        }
                    }
                }
            }
        }

        // ---------------------------------------------------------- detalle
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: Theme.surface
            radius: Theme.radius
            border.color: Theme.border

            EmptyState {
                anchors.centerIn: parent
                visible: root.selected === null
                title: "Selecciona un producto"
                message: "Elige un producto de la lista para ver su ficha."
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spacing
                spacing: 14
                visible: root.selected !== null

                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Label {
                            text: root.selected ? root.selected.name : ""
                            color: Theme.text
                            font.pixelSize: 24
                            font.weight: Font.DemiBold
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                        Label {
                            text: root.selected
                                  ? root.selected.sku + " · " + root.selected.category : ""
                            color: Theme.textMuted
                            font.pixelSize: 14
                        }
                    }
                    Button {
                        text: "Editar"
                        onClicked: root.openForm(root.selected)
                    }
                    Button {
                        text: "Eliminar"
                        onClicked: confirmDialog.ask(
                            "¿Eliminar «" + root.selected.name + "»? Esta acción no se puede deshacer.",
                            function () {
                                if (store.deleteProduct(root.selected.id))
                                    root.selectedId = -1;
                                else
                                    errorDialog.show(store.lastError);
                            })
                    }
                }

                Label {
                    Layout.fillWidth: true
                    text: root.selected ? root.selected.description : ""
                    color: Theme.text
                    font.pixelSize: 14
                    wrapMode: Text.WordWrap
                    visible: text.length > 0
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spacing

                    StatCard {
                        Layout.fillWidth: true
                        title: "Precio"
                        value: root.selected ? store.formatMoney(root.selected.price) : ""
                    }
                    StatCard {
                        Layout.fillWidth: true
                        title: "Stock disponible"
                        value: root.selected ? root.selected.stock : ""
                        subtitle: root.selected && root.selected.stock <= 10
                                  ? "Por debajo del nivel de alerta" : ""
                    }
                    StatCard {
                        Layout.fillWidth: true
                        title: "Valor en inventario"
                        value: root.selected
                               ? store.formatMoney(root.selected.price * root.selected.stock) : ""
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }
    }

    // ------------------------------------------------------------ formulario
    Dialog {
        id: form
        property int editingId: 0
        title: editingId === 0 ? "Nuevo producto" : "Editar producto"
        modal: true
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(520, parent.width - 48)

        contentItem: ColumnLayout {
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                TextField {
                    id: skuField
                    Layout.preferredWidth: 150
                    placeholderText: "SKU *"
                }
                TextField {
                    id: nameField
                    Layout.fillWidth: true
                    placeholderText: "Nombre *"
                }
            }
            TextField {
                id: categoryField
                Layout.fillWidth: true
                placeholderText: "Categoría"
            }
            TextArea {
                id: descriptionField
                Layout.fillWidth: true
                Layout.preferredHeight: 72
                placeholderText: "Descripción"
                wrapMode: TextArea.Wrap
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Label { text: "Precio"; color: Theme.textMuted; font.pixelSize: 12 }
                    TextField {
                        id: priceField
                        Layout.fillWidth: true
                        placeholderText: "0.00"
                        inputMethodHints: Qt.ImhFormattedNumbersOnly
                        validator: RegularExpressionValidator {
                            regularExpression: /[0-9]*([.,][0-9]{0,2})?/
                        }
                    }
                }
                ColumnLayout {
                    spacing: 4
                    Label { text: "Stock"; color: Theme.textMuted; font.pixelSize: 12 }
                    SpinBox {
                        id: stockSpin
                        from: 0
                        to: 1000000
                        editable: true
                    }
                }
            }
            Label {
                id: formError
                Layout.fillWidth: true
                color: Theme.danger
                font.pixelSize: 13
                wrapMode: Text.WordWrap
                visible: text.length > 0
            }
        }

        footer: RowLayout {
            Item { Layout.fillWidth: true }
            Button {
                text: "Cancelar"
                onClicked: form.reject()
            }
            Button {
                text: "Guardar"
                highlighted: true
                enabled: nameField.text.trim().length > 0
                         && skuField.text.trim().length > 0
                onClicked: {
                    const price = Number(priceField.text.replace(",", "."));
                    if (isNaN(price) || price < 0) {
                        formError.text = "Introduce un precio válido.";
                        return;
                    }
                    if (store.saveProduct(form.editingId, skuField.text, nameField.text,
                                          categoryField.text, descriptionField.text,
                                          price, stockSpin.value)) {
                        form.accept();
                    } else {
                        formError.text = store.lastError;
                    }
                }
            }
        }
    }

    ConfirmDialog { id: confirmDialog }
    ErrorDialog { id: errorDialog }
}
