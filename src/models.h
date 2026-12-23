// SPDX-License-Identifier: GPL-2.0-only
#pragma once

#include <QString>
#include <QDateTime>

#include <vector>

namespace labase {

// Entidades de dominio, independientes de la UI y de la base de datos.

struct Customer {
    int id = 0;
    QString name;
    QString company;
    QString email;
    QString phone;
    QString address;
    QString city;
};

struct Product {
    int id = 0;
    QString sku;
    QString name;
    QString category;
    QString description;
    double price = 0.0;
    int stock = 0;
};

struct OrderItem {
    int id = 0;
    int orderId = 0;
    int productId = 0;
    QString productName;
    QString productSku;
    int quantity = 0;
    double unitPrice = 0.0;

    [[nodiscard]] double lineTotal() const { return quantity * unitPrice; }
};

struct Order {
    int id = 0;
    int customerId = 0;
    QString customerName;
    QString status; // Pendiente | Enviado | Entregado | Cancelado
    QDateTime createdAt;
    int itemCount = 0;
    double total = 0.0;
};

// Línea solicitada al crear un pedido (antes de persistir).
struct OrderDraftItem {
    int productId = 0;
    int quantity = 0;
};

struct DashboardStats {
    int customerCount = 0;
    int productCount = 0;
    int orderCount = 0;
    int pendingOrderCount = 0;
    double revenue = 0.0; // suma de pedidos no cancelados
};

inline const std::vector<QString> &orderStatuses()
{
    static const std::vector<QString> statuses{
        QStringLiteral("Pendiente"),
        QStringLiteral("Enviado"),
        QStringLiteral("Entregado"),
        QStringLiteral("Cancelado"),
    };
    return statuses;
}

} // namespace labase
