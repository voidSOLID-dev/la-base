// SPDX-License-Identifier: GPL-2.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ScrollView {
    id: root
    clip: true
    contentWidth: availableWidth

    ColumnLayout {
        width: root.availableWidth
        spacing: Theme.spacing

        Item { Layout.preferredHeight: 8 }

        GridLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 24
            Layout.rightMargin: 24
            columns: width > 980 ? 4 : 2
            columnSpacing: Theme.spacing
            rowSpacing: Theme.spacing

            StatCard {
                Layout.fillWidth: true
                title: "Ingresos (sin cancelados)"
                value: store.formatMoney(store.dashboard.revenue)
                subtitle: store.dashboard.orderCount + " pedidos en total"
            }
            StatCard {
                Layout.fillWidth: true
                title: "Clientes"
                value: store.dashboard.customerCount
            }
            StatCard {
                Layout.fillWidth: true
                title: "Productos"
                value: store.dashboard.productCount
                subtitle: store.lowStockProducts.length + " con stock bajo"
            }
            StatCard {
                Layout.fillWidth: true
                title: "Pedidos pendientes"
                value: store.dashboard.pendingOrderCount
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 24
            Layout.rightMargin: 24
            Layout.bottomMargin: 24
            spacing: Theme.spacing

            // Pedidos recientes
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 300
                color: Theme.surface
                radius: Theme.radius
                border.color: Theme.border

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.spacing
                    spacing: 10

                    Label {
                        text: "Pedidos recientes"
                        color: Theme.text
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }

                    EmptyState {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: store.recentOrders.length === 0
                        title: "Aún no hay pedidos"
                        message: "Cuando registres tu primera venta aparecerá aquí."
                    }

                    Repeater {
                        model: store.recentOrders
                        delegate: RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Label {
                                    text: "Pedido #" + modelData.id + " · " + modelData.customerName
                                    color: Theme.text
                                    font.pixelSize: 14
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
                            StatusChip { status: modelData.status }
                            Label {
                                text: store.formatMoney(modelData.total)
                                color: Theme.text
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }
            }

            // Stock bajo
            Rectangle {
                Layout.preferredWidth: 340
                Layout.fillHeight: true
                Layout.minimumHeight: 300
                color: Theme.surface
                radius: Theme.radius
                border.color: Theme.border

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.spacing
                    spacing: 10

                    Label {
                        text: "Stock bajo"
                        color: Theme.text
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }

                    EmptyState {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: store.lowStockProducts.length === 0
                        title: "Todo en orden"
                        message: "Ningún producto está por debajo del nivel de alerta."
                    }

                    Repeater {
                        model: store.lowStockProducts
                        delegate: RowLayout {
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
                                    text: modelData.sku + " · " + modelData.category
                                    color: Theme.textMuted
                                    font.pixelSize: 12
                                }
                            }
                            Rectangle {
                                radius: height / 2
                                color: Theme.warningSurface
                                implicitWidth: stockLabel.implicitWidth + 18
                                implicitHeight: 24
                                Label {
                                    id: stockLabel
                                    anchors.centerIn: parent
                                    text: modelData.stock + " uds."
                                    color: Theme.warning
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }
                            }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }
            }
        }
    }
}
