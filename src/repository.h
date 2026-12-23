// SPDX-License-Identifier: GPL-2.0-only
#pragma once

#include "models.h"

#include <QString>

#include <optional>
#include <vector>

namespace labase {

// Capa de datos: repositorio SQLite (vía Qt SQL) con el patrón repository,
// igual que en la muestra original, pero con implementación propia.
// Toda la lógica transaccional de stock vive aquí, no en la UI.
class InventoryRepository {
public:
    InventoryRepository();
    ~InventoryRepository();

    InventoryRepository(const InventoryRepository &) = delete;
    InventoryRepository &operator=(const InventoryRepository &) = delete;

    // Abre (o crea) la base de datos, crea el esquema y siembra datos de
    // ejemplo si está vacía.
    bool open(const QString &databasePath, QString *error = nullptr);
    [[nodiscard]] bool isOpen() const;

    // Clientes
    [[nodiscard]] std::vector<Customer> customers() const;
    bool saveCustomer(Customer &customer, QString *error = nullptr); // id==0 inserta
    bool deleteCustomer(int customerId, QString *error = nullptr);

    // Productos
    [[nodiscard]] std::vector<Product> products() const;
    [[nodiscard]] std::optional<Product> product(int productId) const;
    bool saveProduct(Product &product, QString *error = nullptr); // id==0 inserta
    bool deleteProduct(int productId, QString *error = nullptr);

    // Pedidos
    [[nodiscard]] std::vector<Order> orders() const;
    [[nodiscard]] std::vector<Order> ordersForCustomer(int customerId) const;
    [[nodiscard]] std::vector<OrderItem> orderItems(int orderId) const;

    // Crea el pedido y descuenta stock en una sola transacción.
    // Si alguna línea supera el stock disponible, no se guarda nada.
    bool createOrder(int customerId, const std::vector<OrderDraftItem> &items,
                     int *newOrderId = nullptr, QString *error = nullptr);

    // Cambia el estado. Pasar a "Cancelado" repone el stock; salir de
    // "Cancelado" lo vuelve a descontar (validando disponibilidad).
    bool setOrderStatus(int orderId, const QString &status, QString *error = nullptr);

    // Elimina el pedido. Si no estaba cancelado, repone su stock.
    bool deleteOrder(int orderId, QString *error = nullptr);

    // Panel
    [[nodiscard]] DashboardStats stats() const;
    [[nodiscard]] std::vector<Product> lowStockProducts(int threshold = 10, int limit = 6) const;
    [[nodiscard]] std::vector<Order> recentOrders(int limit = 6) const;

private:
    bool createSchema(QString *error);
    bool seedIfEmpty(QString *error);
    [[nodiscard]] std::vector<Order> queryOrders(const QString &whereClause, int bindValue) const;

    QString m_connectionName;
};

} // namespace labase
