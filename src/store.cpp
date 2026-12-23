// SPDX-License-Identifier: GPL-2.0-only
#include "store.h"

#include <QLocale>

namespace {

QVariantMap toMap(const labase::Customer &c)
{
    return {{QStringLiteral("id"), c.id},
            {QStringLiteral("name"), c.name},
            {QStringLiteral("company"), c.company},
            {QStringLiteral("email"), c.email},
            {QStringLiteral("phone"), c.phone},
            {QStringLiteral("address"), c.address},
            {QStringLiteral("city"), c.city}};
}

QVariantMap toMap(const labase::Product &p)
{
    return {{QStringLiteral("id"), p.id},
            {QStringLiteral("sku"), p.sku},
            {QStringLiteral("name"), p.name},
            {QStringLiteral("category"), p.category},
            {QStringLiteral("description"), p.description},
            {QStringLiteral("price"), p.price},
            {QStringLiteral("stock"), p.stock}};
}

QVariantMap toMap(const labase::Order &o)
{
    return {{QStringLiteral("id"), o.id},
            {QStringLiteral("customerId"), o.customerId},
            {QStringLiteral("customerName"), o.customerName},
            {QStringLiteral("status"), o.status},
            {QStringLiteral("createdAt"),
             o.createdAt.toLocalTime().toString(QStringLiteral("dd/MM/yyyy HH:mm"))},
            {QStringLiteral("itemCount"), o.itemCount},
            {QStringLiteral("total"), o.total}};
}

template <typename T>
QVariantList toList(const std::vector<T> &items)
{
    QVariantList list;
    list.reserve(static_cast<qsizetype>(items.size()));
    for (const T &item : items)
        list.append(toMap(item));
    return list;
}

} // namespace

InventoryStore::InventoryStore(QObject *parent)
    : QObject(parent)
{
}

bool InventoryStore::openDatabase(const QString &path, QString *error)
{
    if (!m_repository.open(path, error))
        return false;
    refresh();
    return true;
}

QStringList InventoryStore::orderStatuses() const
{
    QStringList result;
    for (const QString &status : labase::orderStatuses())
        result.append(status);
    return result;
}

QString InventoryStore::formatMoney(double amount) const
{
    return QLocale(QStringLiteral("es_MX")).toCurrencyString(amount, QStringLiteral("$"));
}

void InventoryStore::refresh()
{
    m_customers = toList(m_repository.customers());
    m_products = toList(m_repository.products());
    m_orders = toList(m_repository.orders());
    m_lowStock = toList(m_repository.lowStockProducts());
    m_recentOrders = toList(m_repository.recentOrders());
    const labase::DashboardStats stats = m_repository.stats();
    m_dashboard = {{QStringLiteral("customerCount"), stats.customerCount},
                   {QStringLiteral("productCount"), stats.productCount},
                   {QStringLiteral("orderCount"), stats.orderCount},
                   {QStringLiteral("pendingOrderCount"), stats.pendingOrderCount},
                   {QStringLiteral("revenue"), stats.revenue}};
    emit dataChanged();
}

bool InventoryStore::finish(bool ok, const QString &error)
{
    m_lastError = ok ? QString() : error;
    emit lastErrorChanged();
    if (ok)
        refresh();
    return ok;
}

bool InventoryStore::saveCustomer(int id, const QString &name, const QString &company,
                                  const QString &email, const QString &phone,
                                  const QString &address, const QString &city)
{
    labase::Customer customer{id, name, company, email, phone, address, city};
    QString error;
    return finish(m_repository.saveCustomer(customer, &error), error);
}

bool InventoryStore::deleteCustomer(int id)
{
    QString error;
    return finish(m_repository.deleteCustomer(id, &error), error);
}

bool InventoryStore::saveProduct(int id, const QString &sku, const QString &name,
                                 const QString &category, const QString &description,
                                 double price, int stock)
{
    labase::Product product{id, sku, name, category, description, price, stock};
    QString error;
    return finish(m_repository.saveProduct(product, &error), error);
}

bool InventoryStore::deleteProduct(int id)
{
    QString error;
    return finish(m_repository.deleteProduct(id, &error), error);
}

bool InventoryStore::createOrder(int customerId, const QVariantList &items)
{
    std::vector<labase::OrderDraftItem> draft;
    draft.reserve(static_cast<std::size_t>(items.size()));
    for (const QVariant &entry : items) {
        const QVariantMap map = entry.toMap();
        draft.push_back({map.value(QStringLiteral("productId")).toInt(),
                         map.value(QStringLiteral("quantity")).toInt()});
    }
    QString error;
    return finish(m_repository.createOrder(customerId, draft, nullptr, &error), error);
}

bool InventoryStore::setOrderStatus(int id, const QString &status)
{
    QString error;
    return finish(m_repository.setOrderStatus(id, status, &error), error);
}

bool InventoryStore::deleteOrder(int id)
{
    QString error;
    return finish(m_repository.deleteOrder(id, &error), error);
}

QVariantList InventoryStore::orderItems(int orderId) const
{
    QVariantList list;
    for (const labase::OrderItem &item : m_repository.orderItems(orderId)) {
        list.append(QVariantMap{{QStringLiteral("id"), item.id},
                                {QStringLiteral("productId"), item.productId},
                                {QStringLiteral("productName"), item.productName},
                                {QStringLiteral("productSku"), item.productSku},
                                {QStringLiteral("quantity"), item.quantity},
                                {QStringLiteral("unitPrice"), item.unitPrice},
                                {QStringLiteral("lineTotal"), item.lineTotal()}});
    }
    return list;
}

QVariantList InventoryStore::ordersForCustomer(int customerId) const
{
    return toList(m_repository.ordersForCustomer(customerId));
}
