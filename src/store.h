// SPDX-License-Identifier: GPL-2.0-only
#pragma once

#include "repository.h"

#include <QObject>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

// View-model expuesto a QML como propiedad de contexto "store".
// Traduce las entidades tipadas del repositorio a QVariantMap/List para QML
// y concentra las operaciones que la UI puede invocar.
class InventoryStore : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList customers READ customers NOTIFY dataChanged)
    Q_PROPERTY(QVariantList products READ products NOTIFY dataChanged)
    Q_PROPERTY(QVariantList orders READ orders NOTIFY dataChanged)
    Q_PROPERTY(QVariantList lowStockProducts READ lowStockProducts NOTIFY dataChanged)
    Q_PROPERTY(QVariantList recentOrders READ recentOrders NOTIFY dataChanged)
    Q_PROPERTY(QVariantMap dashboard READ dashboard NOTIFY dataChanged)
    Q_PROPERTY(QStringList orderStatuses READ orderStatuses CONSTANT)
    Q_PROPERTY(QString lastError READ lastError NOTIFY lastErrorChanged)

public:
    explicit InventoryStore(QObject *parent = nullptr);

    bool openDatabase(const QString &path, QString *error = nullptr);

    [[nodiscard]] QVariantList customers() const { return m_customers; }
    [[nodiscard]] QVariantList products() const { return m_products; }
    [[nodiscard]] QVariantList orders() const { return m_orders; }
    [[nodiscard]] QVariantList lowStockProducts() const { return m_lowStock; }
    [[nodiscard]] QVariantList recentOrders() const { return m_recentOrders; }
    [[nodiscard]] QVariantMap dashboard() const { return m_dashboard; }
    [[nodiscard]] QStringList orderStatuses() const;
    [[nodiscard]] QString lastError() const { return m_lastError; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE QString formatMoney(double amount) const;

    Q_INVOKABLE bool saveCustomer(int id, const QString &name, const QString &company,
                                  const QString &email, const QString &phone,
                                  const QString &address, const QString &city);
    Q_INVOKABLE bool deleteCustomer(int id);

    Q_INVOKABLE bool saveProduct(int id, const QString &sku, const QString &name,
                                 const QString &category, const QString &description,
                                 double price, int stock);
    Q_INVOKABLE bool deleteProduct(int id);

    // items: lista de mapas {productId, quantity}
    Q_INVOKABLE bool createOrder(int customerId, const QVariantList &items);
    Q_INVOKABLE bool setOrderStatus(int id, const QString &status);
    Q_INVOKABLE bool deleteOrder(int id);
    Q_INVOKABLE QVariantList orderItems(int orderId) const;
    Q_INVOKABLE QVariantList ordersForCustomer(int customerId) const;

signals:
    void dataChanged();
    void lastErrorChanged();

private:
    bool finish(bool ok, const QString &error);

    labase::InventoryRepository m_repository;
    QVariantList m_customers;
    QVariantList m_products;
    QVariantList m_orders;
    QVariantList m_lowStock;
    QVariantList m_recentOrders;
    QVariantMap m_dashboard;
    QString m_lastError;
};
