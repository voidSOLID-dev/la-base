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
        return store.customers.filter(function (c) {
            return query.length === 0
                || c.name.toLowerCase().includes(query)
                || c.company.toLowerCase().includes(query)
                || c.email.toLowerCase().includes(query)
                || c.city.toLowerCase().includes(query);
        });
    }
    readonly property var selected: {
        const list = store.customers;
        for (let i = 0; i < list.length; ++i)
            if (list[i].id === selectedId)
                return list[i];
        return null;
    }
    readonly property var customerOrders: {
        const trigger = store.orders; // reevalúa al cambiar los pedidos
        return selected ? store.ordersForCustomer(selected.id) : [];
    }

    function openForm(customer) {
        form.editingId = customer ? customer.id : 0;
        nameField.text = customer ? customer.name : "";
        companyField.text = customer ? customer.company : "";
        emailField.text = customer ? customer.email : "";
        phoneField.text = customer ? customer.phone : "";
        addressField.text = customer ? customer.address : "";
        cityField.text = customer ? customer.city : "";
        formError.text = "";
        form.open();
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: Theme.spacing

        // ---------------------------------------------------------- maestro
        Rectangle {
            Layout.preferredWidth: 380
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
                        placeholderText: "Buscar clientes…"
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
                    title: store.customers.length === 0 ? "Sin clientes todavía" : "Sin resultados"
                    message: store.customers.length === 0
                        ? "Crea tu primer cliente con el botón Nuevo."
                        : "Ningún cliente coincide con la búsqueda."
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

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 1
                            Item { Layout.fillHeight: true }
                            Label {
                                text: modelData.name
                                color: Theme.text
                                font.pixelSize: 15
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Label {
                                text: [modelData.company, modelData.city]
                                          .filter(function (s) { return s.length > 0; })
                                          .join(" · ")
                                color: Theme.textMuted
                                font.pixelSize: 12
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Item { Layout.fillHeight: true }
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
                title: "Selecciona un cliente"
                message: "Elige un cliente de la lista para ver su ficha y sus pedidos."
            }

            ScrollView {
                id: customerDetailScroll
                anchors.fill: parent
                anchors.margins: Theme.spacing
                visible: root.selected !== null
                clip: true
                contentWidth: availableWidth

                ColumnLayout {
                    width: customerDetailScroll.availableWidth
                    spacing: 14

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
                            }
                            Label {
                                text: root.selected ? root.selected.company : ""
                                color: Theme.textMuted
                                font.pixelSize: 14
                                visible: text.length > 0
                            }
                        }
                        Button {
                            text: "Editar"
                            onClicked: root.openForm(root.selected)
                        }
                        Button {
                            text: "Eliminar"
                            onClicked: confirmDialog.ask(
                                "¿Eliminar a «" + root.selected.name + "»? Esta acción no se puede deshacer.",
                                function () {
                                    if (store.deleteCustomer(root.selected.id))
                                        root.selectedId = -1;
                                    else
                                        errorDialog.show(store.lastError);
                                })
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 24
                        rowSpacing: 10

                        Repeater {
                            model: root.selected ? [
                                { "label": "Correo", "value": root.selected.email },
                                { "label": "Teléfono", "value": root.selected.phone },
                                { "label": "Dirección", "value": root.selected.address },
                                { "label": "Ciudad", "value": root.selected.city }
                            ] : []
                            delegate: ColumnLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 1
                                Label {
                                    text: modelData.label
                                    color: Theme.textMuted
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }
                                Label {
                                    text: modelData.value.length > 0 ? modelData.value : "—"
                                    color: Theme.text
                                    font.pixelSize: 14
                                    wrapMode: Text.WordWrap
                                    Layout.fillWidth: true
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Theme.border
                    }

                    Label {
                        text: "Pedidos del cliente"
                        color: Theme.text
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }

                    Label {
                        visible: root.customerOrders.length === 0
                        text: "Este cliente aún no tiene pedidos."
                        color: Theme.textMuted
                        font.pixelSize: 13
                    }

                    Repeater {
                        model: root.customerOrders
                        delegate: RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 12
                            Label {
                                Layout.fillWidth: true
                                text: "Pedido #" + modelData.id + " · " + modelData.createdAt
                                color: Theme.text
                                font.pixelSize: 14
                            }
                            StatusChip { status: modelData.status }
                            Label {
                                text: store.formatMoney(modelData.total)
                                color: Theme.text
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------ formulario
    Dialog {
        id: form
        property int editingId: 0
        title: editingId === 0 ? "Nuevo cliente" : "Editar cliente"
        modal: true
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(520, parent.width - 48)

        contentItem: ColumnLayout {
            spacing: 10

            TextField {
                id: nameField
                Layout.fillWidth: true
                placeholderText: "Nombre *"
            }
            TextField {
                id: companyField
                Layout.fillWidth: true
                placeholderText: "Empresa"
            }
            RowLayout {
                Layout.fillWidth: true
                TextField {
                    id: emailField
                    Layout.fillWidth: true
                    placeholderText: "Correo"
                    inputMethodHints: Qt.ImhEmailCharactersOnly
                }
                TextField {
                    id: phoneField
                    Layout.fillWidth: true
                    placeholderText: "Teléfono"
                }
            }
            RowLayout {
                Layout.fillWidth: true
                TextField {
                    id: addressField
                    Layout.fillWidth: true
                    placeholderText: "Dirección"
                }
                TextField {
                    id: cityField
                    Layout.preferredWidth: 170
                    placeholderText: "Ciudad"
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
                onClicked: {
                    const email = emailField.text.trim();
                    if (email.length > 0 && !email.includes("@")) {
                        formError.text = "El correo no parece válido.";
                        return;
                    }
                    if (store.saveCustomer(form.editingId, nameField.text, companyField.text,
                                           emailField.text, phoneField.text,
                                           addressField.text, cityField.text)) {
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
