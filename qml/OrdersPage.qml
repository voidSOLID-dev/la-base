// SPDX-License-Identifier: GPL-2.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    property int selectedId: -1
    property string searchText: ""
    property string statusFilter: "Todos"

    readonly property var filtered: {
        const query = searchText.trim().toLowerCase();
        return store.orders.filter(function (o) {
            const matchesStatus = root.statusFilter === "Todos" || o.status === root.statusFilter;
            const matchesSearch = query.length === 0
                || o.customerName.toLowerCase().includes(query)
                || String(o.id).includes(query);
            return matchesStatus && matchesSearch;
        });
    }
    readonly property var selected: {
        const list = store.orders;
        for (let i = 0; i < list.length; ++i)
            if (list[i].id === selectedId)
                return list[i];
        return null;
    }
    readonly property var selectedItems: {
        const trigger = store.orders; // reevalúa al cambiar los pedidos
        return selected ? store.orderItems(selected.id) : [];
    }

    function syncStatusCombo() {
        statusCombo.currentIndex = selected
            ? store.orderStatuses.indexOf(selected.status) : -1;
    }
    onSelectedIdChanged: syncStatusCombo()
    Connections {
        target: store
        function onDataChanged() { root.syncStatusCombo(); }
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
                        placeholderText: "Buscar por cliente o n.º…"
                        onTextChanged: root.searchText = text
                    }
                    Button {
                        text: "Nuevo pedido"
                        highlighted: true
                        enabled: store.customers.length > 0 && store.products.length > 0
                        onClicked: orderForm.openNew()
                    }
                }
                ComboBox {
                    Layout.fillWidth: true
                    model: ["Todos"].concat(store.orderStatuses)
                    onCurrentTextChanged: root.statusFilter = currentText
                }

                EmptyState {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.filtered.length === 0
                    title: store.orders.length === 0 ? "Sin pedidos todavía" : "Sin resultados"
                    message: store.orders.length === 0
                        ? "Registra tu primera venta con el botón Nuevo pedido."
                        : "Ningún pedido coincide con la búsqueda o el filtro."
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
                        height: 66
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
                                    text: "Pedido #" + modelData.id + " · " + modelData.customerName
                                    color: Theme.text
                                    font.pixelSize: 15
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Label {
                                    text: modelData.createdAt + " · " + modelData.itemCount + " artículos"
                                    color: Theme.textMuted
                                    font.pixelSize: 12
                                }
                            }
                            ColumnLayout {
                                spacing: 3
                                StatusChip {
                                    status: modelData.status
                                    Layout.alignment: Qt.AlignRight
                                }
                                Label {
                                    text: store.formatMoney(modelData.total)
                                    color: Theme.text
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                    Layout.alignment: Qt.AlignRight
                                }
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
                title: "Selecciona un pedido"
                message: "Elige un pedido de la lista para ver sus líneas y cambiar su estado."
            }

            ScrollView {
                id: orderDetailScroll
                anchors.fill: parent
                anchors.margins: Theme.spacing
                visible: root.selected !== null
                clip: true
                contentWidth: availableWidth

                ColumnLayout {
                    width: orderDetailScroll.availableWidth
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Label {
                                text: root.selected ? "Pedido #" + root.selected.id : ""
                                color: Theme.text
                                font.pixelSize: 24
                                font.weight: Font.DemiBold
                            }
                            Label {
                                text: root.selected
                                      ? root.selected.customerName + " · " + root.selected.createdAt
                                      : ""
                                color: Theme.textMuted
                                font.pixelSize: 14
                            }
                        }
                        StatusChip { status: root.selected ? root.selected.status : "" }
                        Button {
                            text: "Eliminar"
                            onClicked: confirmDialog.ask(
                                "¿Eliminar el pedido #" + root.selected.id
                                + "? Si no estaba cancelado, su stock se repondrá.",
                                function () {
                                    if (store.deleteOrder(root.selected.id))
                                        root.selectedId = -1;
                                    else
                                        errorDialog.show(store.lastError);
                                })
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Label {
                            text: "Estado"
                            color: Theme.textMuted
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }
                        ComboBox {
                            id: statusCombo
                            Layout.preferredWidth: 200
                            model: store.orderStatuses
                            onActivated: {
                                if (root.selected && currentText !== root.selected.status
                                        && !store.setOrderStatus(root.selected.id, currentText)) {
                                    errorDialog.show(store.lastError);
                                    root.syncStatusCombo();
                                }
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            text: "Cancelar repone el stock; reactivar lo vuelve a descontar."
                            color: Theme.textMuted
                            font.pixelSize: 12
                            wrapMode: Text.WordWrap
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Theme.border
                    }

                    Repeater {
                        model: root.selectedItems
                        delegate: RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 12
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Label {
                                    text: modelData.productName
                                    color: Theme.text
                                    font.pixelSize: 14
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Label {
                                    text: modelData.productSku + " · "
                                          + modelData.quantity + " × "
                                          + store.formatMoney(modelData.unitPrice)
                                    color: Theme.textMuted
                                    font.pixelSize: 12
                                }
                            }
                            Label {
                                text: store.formatMoney(modelData.lineTotal)
                                color: Theme.text
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Theme.border
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Label {
                            Layout.fillWidth: true
                            text: "Total"
                            color: Theme.text
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                        }
                        Label {
                            text: root.selected ? store.formatMoney(root.selected.total) : ""
                            color: Theme.text
                            font.pixelSize: 20
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }
        }
    }

    // ------------------------------------------------------ nuevo pedido
    Dialog {
        id: orderForm
        property var draftLines: []

        title: "Nuevo pedido"
        modal: true
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(640, parent.width - 48)

        readonly property double draftTotal: draftLines.reduce(
            function (sum, line) { return sum + line.quantity * line.unitPrice; }, 0)

        function openNew() {
            draftLines = [];
            formError.text = "";
            quantitySpin.value = 1;
            open();
        }

        function productById(id) {
            for (let i = 0; i < store.products.length; ++i)
                if (store.products[i].id === id)
                    return store.products[i];
            return null;
        }

        contentItem: ColumnLayout {
            spacing: 12

            Label {
                text: "Cliente"
                color: Theme.textMuted
                font.pixelSize: 12
                font.weight: Font.Medium
            }
            ComboBox {
                id: customerCombo
                Layout.fillWidth: true
                model: store.customers
                textRole: "name"
                valueRole: "id"
            }

            Label {
                text: "Añadir producto"
                color: Theme.textMuted
                font.pixelSize: 12
                font.weight: Font.Medium
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                ComboBox {
                    id: productCombo
                    Layout.fillWidth: true
                    model: store.products
                    textRole: "name"
                    valueRole: "id"
                }
                SpinBox {
                    id: quantitySpin
                    from: 1
                    to: 100000
                    editable: true
                }
                Button {
                    text: "Añadir"
                    onClicked: {
                        const product = orderForm.productById(productCombo.currentValue);
                        if (!product)
                            return;
                        const lines = orderForm.draftLines.slice();
                        let found = false;
                        for (let i = 0; i < lines.length; ++i) {
                            if (lines[i].productId === product.id) {
                                lines[i] = {
                                    "productId": product.id,
                                    "name": product.name,
                                    "quantity": lines[i].quantity + quantitySpin.value,
                                    "unitPrice": product.price,
                                    "stock": product.stock
                                };
                                found = true;
                            }
                        }
                        if (!found) {
                            lines.push({
                                "productId": product.id,
                                "name": product.name,
                                "quantity": quantitySpin.value,
                                "unitPrice": product.price,
                                "stock": product.stock
                            });
                        }
                        orderForm.draftLines = lines;
                        formError.text = "";
                    }
                }
            }
            Label {
                readonly property var current: orderForm.productById(productCombo.currentValue)
                text: current
                      ? "Stock disponible: " + current.stock + " · Precio: "
                        + store.formatMoney(current.price)
                      : ""
                color: Theme.textMuted
                font.pixelSize: 12
            }

            EmptyState {
                Layout.fillWidth: true
                visible: orderForm.draftLines.length === 0
                title: "Sin líneas todavía"
                message: "Añade al menos un producto para crear el pedido."
            }

            Repeater {
                model: orderForm.draftLines
                delegate: RowLayout {
                    required property int index
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 12

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Label {
                            text: modelData.name
                            color: Theme.text
                            font.pixelSize: 14
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Label {
                            text: modelData.quantity + " × " + store.formatMoney(modelData.unitPrice)
                                  + (modelData.quantity > modelData.stock
                                     ? "  ·  supera el stock (" + modelData.stock + ")" : "")
                            color: modelData.quantity > modelData.stock
                                   ? Theme.danger : Theme.textMuted
                            font.pixelSize: 12
                        }
                    }
                    Label {
                        text: store.formatMoney(modelData.quantity * modelData.unitPrice)
                        color: Theme.text
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                    }
                    Button {
                        text: "Quitar"
                        flat: true
                        onClicked: {
                            const lines = orderForm.draftLines.slice();
                            lines.splice(index, 1);
                            orderForm.draftLines = lines;
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Label {
                    Layout.fillWidth: true
                    text: "Total"
                    color: Theme.text
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }
                Label {
                    text: store.formatMoney(orderForm.draftTotal)
                    color: Theme.text
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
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
                onClicked: orderForm.reject()
            }
            Button {
                text: "Crear pedido"
                highlighted: true
                enabled: orderForm.draftLines.length > 0 && customerCombo.currentValue !== undefined
                onClicked: {
                    const items = orderForm.draftLines.map(function (line) {
                        return { "productId": line.productId, "quantity": line.quantity };
                    });
                    if (store.createOrder(customerCombo.currentValue, items)) {
                        orderForm.accept();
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
