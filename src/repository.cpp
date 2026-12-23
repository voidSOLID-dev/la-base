// SPDX-License-Identifier: GPL-2.0-only
#include "repository.h"

#include <QSqlDatabase>
#include <QSqlError>
#include <QSqlQuery>
#include <QUuid>
#include <QVariant>

#include <algorithm>
#include <map>

namespace labase {
namespace {

// Un QString nulo se enlazaría como NULL; las columnas de texto son NOT NULL.
QString nz(const QString &value)
{
    return value.isNull() ? QStringLiteral("") : value.trimmed();
}

void setError(QString *error, const QString &message)
{
    if (error)
        *error = message;
}

bool execQuery(QSqlQuery &query, QString *error, const QString &context)
{
    if (query.exec())
        return true;
    setError(error, QStringLiteral("%1: %2").arg(context, query.lastError().text()));
    return false;
}

Customer customerFromQuery(const QSqlQuery &q)
{
    Customer c;
    c.id = q.value(QStringLiteral("id")).toInt();
    c.name = q.value(QStringLiteral("name")).toString();
    c.company = q.value(QStringLiteral("company")).toString();
    c.email = q.value(QStringLiteral("email")).toString();
    c.phone = q.value(QStringLiteral("phone")).toString();
    c.address = q.value(QStringLiteral("address")).toString();
    c.city = q.value(QStringLiteral("city")).toString();
    return c;
}

Product productFromQuery(const QSqlQuery &q)
{
    Product p;
    p.id = q.value(QStringLiteral("id")).toInt();
    p.sku = q.value(QStringLiteral("sku")).toString();
    p.name = q.value(QStringLiteral("name")).toString();
    p.category = q.value(QStringLiteral("category")).toString();
    p.description = q.value(QStringLiteral("description")).toString();
    p.price = q.value(QStringLiteral("price")).toDouble();
    p.stock = q.value(QStringLiteral("stock")).toInt();
    return p;
}

Order orderFromQuery(const QSqlQuery &q)
{
    Order o;
    o.id = q.value(QStringLiteral("id")).toInt();
    o.customerId = q.value(QStringLiteral("customer_id")).toInt();
    o.customerName = q.value(QStringLiteral("customer_name")).toString();
    o.status = q.value(QStringLiteral("status")).toString();
    o.createdAt = QDateTime::fromString(q.value(QStringLiteral("created_at")).toString(), Qt::ISODate);
    o.itemCount = q.value(QStringLiteral("item_count")).toInt();
    o.total = q.value(QStringLiteral("total")).toDouble();
    return o;
}

constexpr auto kCancelled = "Cancelado";

} // namespace

InventoryRepository::InventoryRepository()
    : m_connectionName(QUuid::createUuid().toString(QUuid::WithoutBraces))
{
}

InventoryRepository::~InventoryRepository()
{
    {
        QSqlDatabase db = QSqlDatabase::database(m_connectionName, false);
        if (db.isValid() && db.isOpen())
            db.close();
    }
    QSqlDatabase::removeDatabase(m_connectionName);
}

bool InventoryRepository::isOpen() const
{
    const QSqlDatabase db = QSqlDatabase::database(m_connectionName, false);
    return db.isValid() && db.isOpen();
}

bool InventoryRepository::open(const QString &databasePath, QString *error)
{
    QSqlDatabase db = QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"), m_connectionName);
    db.setDatabaseName(databasePath);
    if (!db.open()) {
        setError(error, QStringLiteral("No se pudo abrir la base de datos: %1")
                            .arg(db.lastError().text()));
        return false;
    }
    QSqlQuery pragma(db);
    pragma.exec(QStringLiteral("PRAGMA foreign_keys = ON"));
    return createSchema(error) && seedIfEmpty(error);
}

bool InventoryRepository::createSchema(QString *error)
{
    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    const QStringList statements{
        QStringLiteral(R"(
            CREATE TABLE IF NOT EXISTS customers (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL,
                company TEXT NOT NULL DEFAULT '',
                email TEXT NOT NULL DEFAULT '',
                phone TEXT NOT NULL DEFAULT '',
                address TEXT NOT NULL DEFAULT '',
                city TEXT NOT NULL DEFAULT ''
            ))"),
        QStringLiteral(R"(
            CREATE TABLE IF NOT EXISTS products (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sku TEXT NOT NULL UNIQUE,
                name TEXT NOT NULL,
                category TEXT NOT NULL DEFAULT '',
                description TEXT NOT NULL DEFAULT '',
                price REAL NOT NULL DEFAULT 0 CHECK (price >= 0),
                stock INTEGER NOT NULL DEFAULT 0 CHECK (stock >= 0)
            ))"),
        QStringLiteral(R"(
            CREATE TABLE IF NOT EXISTS orders (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                customer_id INTEGER NOT NULL REFERENCES customers(id),
                status TEXT NOT NULL DEFAULT 'Pendiente',
                created_at TEXT NOT NULL
            ))"),
        QStringLiteral(R"(
            CREATE TABLE IF NOT EXISTS order_items (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                order_id INTEGER NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
                product_id INTEGER NOT NULL REFERENCES products(id),
                quantity INTEGER NOT NULL CHECK (quantity > 0),
                unit_price REAL NOT NULL CHECK (unit_price >= 0)
            ))"),
    };
    for (const QString &sql : statements) {
        QSqlQuery query(db);
        query.prepare(sql);
        if (!execQuery(query, error, QStringLiteral("Error creando el esquema")))
            return false;
    }
    return true;
}

bool InventoryRepository::seedIfEmpty(QString *error)
{
    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    QSqlQuery count(db);
    if (!count.exec(QStringLiteral("SELECT COUNT(*) FROM customers")) || !count.next()) {
        setError(error, count.lastError().text());
        return false;
    }
    if (count.value(0).toInt() > 0)
        return true;

    // Datos ficticios de ejemplo, escritos para esta recreación.
    const std::vector<Customer> seedCustomers{
        {0, QStringLiteral("Valeria Montes"), QStringLiteral("Montes Retail Group"),
         QStringLiteral("valeria@montesretail.example"), QStringLiteral("+52 55 0101 2233"),
         QStringLiteral("Av. Reforma 222"), QStringLiteral("Ciudad de México")},
        {0, QStringLiteral("Diego Herrera"), QStringLiteral("Herrera Distribuciones"),
         QStringLiteral("diego@herrera.example"), QStringLiteral("+52 33 0144 5566"),
         QStringLiteral("Calz. Independencia 840"), QStringLiteral("Guadalajara")},
        {0, QStringLiteral("Camila Ríos"), QStringLiteral("Ríos & Asociados"),
         QStringLiteral("camila@rios.example"), QStringLiteral("+52 81 0177 8899"),
         QStringLiteral("Av. Constitución 1200"), QStringLiteral("Monterrey")},
        {0, QStringLiteral("Andrés Solís"), QStringLiteral("Solís Comercial"),
         QStringLiteral("andres@solis.example"), QStringLiteral("+52 222 010 3344"),
         QStringLiteral("Blvd. Atlixcáyotl 5320"), QStringLiteral("Puebla")},
    };
    const std::vector<Product> seedProducts{
        {0, QStringLiteral("LB-1001"), QStringLiteral("Laptop empresarial 14\""),
         QStringLiteral("Cómputo"), QStringLiteral("Equipo ligero para trabajo de oficina."),
         18999.0, 24},
        {0, QStringLiteral("LB-1002"), QStringLiteral("Monitor 27\" QHD"),
         QStringLiteral("Cómputo"), QStringLiteral("Panel IPS con ajuste de altura."),
         6499.0, 8},
        {0, QStringLiteral("LB-2001"), QStringLiteral("Silla ergonómica"),
         QStringLiteral("Mobiliario"), QStringLiteral("Respaldo de malla y soporte lumbar."),
         4799.0, 31},
        {0, QStringLiteral("LB-2002"), QStringLiteral("Escritorio ajustable"),
         QStringLiteral("Mobiliario"), QStringLiteral("Altura eléctrica con memoria."),
         8999.0, 5},
        {0, QStringLiteral("LB-3001"), QStringLiteral("Audífonos con cancelación de ruido"),
         QStringLiteral("Audio"), QStringLiteral("Bluetooth, 40 h de batería."),
         3299.0, 57},
        {0, QStringLiteral("LB-3002"), QStringLiteral("Bocina portátil"),
         QStringLiteral("Audio"), QStringLiteral("Resistente al agua IPX7."),
         1499.0, 3},
        {0, QStringLiteral("LB-4001"), QStringLiteral("Mochila antirrobo"),
         QStringLiteral("Accesorios"), QStringLiteral("Compartimento para laptop de 16\"."),
         1199.0, 73},
        {0, QStringLiteral("LB-4002"), QStringLiteral("Hub USB-C 7 en 1"),
         QStringLiteral("Accesorios"), QStringLiteral("HDMI 4K, lector SD y carga de 100 W."),
         899.0, 112},
    };

    if (!db.transaction()) {
        setError(error, db.lastError().text());
        return false;
    }
    for (Customer customer : seedCustomers) {
        if (!saveCustomer(customer, error)) {
            db.rollback();
            return false;
        }
    }
    std::vector<int> productIds;
    for (Product product : seedProducts) {
        if (!saveProduct(product, error)) {
            db.rollback();
            return false;
        }
        productIds.push_back(product.id);
    }
    db.commit();

    // Un par de pedidos de ejemplo (descuentan stock como cualquier pedido).
    const auto customersNow = customers();
    if (customersNow.size() >= 2 && productIds.size() >= 4) {
        createOrder(customersNow[0].id, {{productIds[0], 2}, {productIds[4], 2}});
        createOrder(customersNow[1].id, {{productIds[2], 6}});
        const auto ordersNow = orders();
        if (!ordersNow.empty())
            setOrderStatus(ordersNow.front().id, QStringLiteral("Enviado"));
    }
    return true;
}

// ---------------------------------------------------------------- clientes

std::vector<Customer> InventoryRepository::customers() const
{
    std::vector<Customer> result;
    QSqlQuery query(QSqlDatabase::database(m_connectionName));
    if (query.exec(QStringLiteral("SELECT * FROM customers ORDER BY name COLLATE NOCASE"))) {
        while (query.next())
            result.push_back(customerFromQuery(query));
    }
    return result;
}

bool InventoryRepository::saveCustomer(Customer &customer, QString *error)
{
    if (nz(customer.name).isEmpty()) {
        setError(error, QStringLiteral("El nombre del cliente es obligatorio."));
        return false;
    }
    QSqlQuery query(QSqlDatabase::database(m_connectionName));
    if (customer.id == 0) {
        query.prepare(QStringLiteral(
            "INSERT INTO customers (name, company, email, phone, address, city) "
            "VALUES (:name, :company, :email, :phone, :address, :city)"));
    } else {
        query.prepare(QStringLiteral(
            "UPDATE customers SET name=:name, company=:company, email=:email, "
            "phone=:phone, address=:address, city=:city WHERE id=:id"));
        query.bindValue(QStringLiteral(":id"), customer.id);
    }
    query.bindValue(QStringLiteral(":name"), nz(customer.name));
    query.bindValue(QStringLiteral(":company"), nz(customer.company));
    query.bindValue(QStringLiteral(":email"), nz(customer.email));
    query.bindValue(QStringLiteral(":phone"), nz(customer.phone));
    query.bindValue(QStringLiteral(":address"), nz(customer.address));
    query.bindValue(QStringLiteral(":city"), nz(customer.city));
    if (!execQuery(query, error, QStringLiteral("No se pudo guardar el cliente")))
        return false;
    if (customer.id == 0)
        customer.id = query.lastInsertId().toInt();
    return true;
}

bool InventoryRepository::deleteCustomer(int customerId, QString *error)
{
    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    QSqlQuery check(db);
    check.prepare(QStringLiteral("SELECT COUNT(*) FROM orders WHERE customer_id = :id"));
    check.bindValue(QStringLiteral(":id"), customerId);
    if (check.exec() && check.next() && check.value(0).toInt() > 0) {
        setError(error, QStringLiteral(
                            "No se puede eliminar: el cliente tiene pedidos registrados."));
        return false;
    }
    QSqlQuery query(db);
    query.prepare(QStringLiteral("DELETE FROM customers WHERE id = :id"));
    query.bindValue(QStringLiteral(":id"), customerId);
    return execQuery(query, error, QStringLiteral("No se pudo eliminar el cliente"));
}

// ---------------------------------------------------------------- productos

std::vector<Product> InventoryRepository::products() const
{
    std::vector<Product> result;
    QSqlQuery query(QSqlDatabase::database(m_connectionName));
    if (query.exec(QStringLiteral("SELECT * FROM products ORDER BY name COLLATE NOCASE"))) {
        while (query.next())
            result.push_back(productFromQuery(query));
    }
    return result;
}

std::optional<Product> InventoryRepository::product(int productId) const
{
    QSqlQuery query(QSqlDatabase::database(m_connectionName));
    query.prepare(QStringLiteral("SELECT * FROM products WHERE id = :id"));
    query.bindValue(QStringLiteral(":id"), productId);
    if (query.exec() && query.next())
        return productFromQuery(query);
    return std::nullopt;
}

bool InventoryRepository::saveProduct(Product &product, QString *error)
{
    if (nz(product.name).isEmpty() || nz(product.sku).isEmpty()) {
        setError(error, QStringLiteral("El nombre y el SKU del producto son obligatorios."));
        return false;
    }
    if (product.price < 0 || product.stock < 0) {
        setError(error, QStringLiteral("El precio y el stock no pueden ser negativos."));
        return false;
    }
    QSqlQuery query(QSqlDatabase::database(m_connectionName));
    if (product.id == 0) {
        query.prepare(QStringLiteral(
            "INSERT INTO products (sku, name, category, description, price, stock) "
            "VALUES (:sku, :name, :category, :description, :price, :stock)"));
    } else {
        query.prepare(QStringLiteral(
            "UPDATE products SET sku=:sku, name=:name, category=:category, "
            "description=:description, price=:price, stock=:stock WHERE id=:id"));
        query.bindValue(QStringLiteral(":id"), product.id);
    }
    query.bindValue(QStringLiteral(":sku"), nz(product.sku));
    query.bindValue(QStringLiteral(":name"), nz(product.name));
    query.bindValue(QStringLiteral(":category"), nz(product.category));
    query.bindValue(QStringLiteral(":description"), nz(product.description));
    query.bindValue(QStringLiteral(":price"), product.price);
    query.bindValue(QStringLiteral(":stock"), product.stock);
    if (!query.exec()) {
        const QString detail = query.lastError().text();
        setError(error, detail.contains(QStringLiteral("UNIQUE"), Qt::CaseInsensitive)
                            ? QStringLiteral("Ya existe un producto con ese SKU.")
                            : QStringLiteral("No se pudo guardar el producto: %1").arg(detail));
        return false;
    }
    if (product.id == 0)
        product.id = query.lastInsertId().toInt();
    return true;
}

bool InventoryRepository::deleteProduct(int productId, QString *error)
{
    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    QSqlQuery check(db);
    check.prepare(QStringLiteral("SELECT COUNT(*) FROM order_items WHERE product_id = :id"));
    check.bindValue(QStringLiteral(":id"), productId);
    if (check.exec() && check.next() && check.value(0).toInt() > 0) {
        setError(error, QStringLiteral(
                            "No se puede eliminar: el producto aparece en pedidos registrados."));
        return false;
    }
    QSqlQuery query(db);
    query.prepare(QStringLiteral("DELETE FROM products WHERE id = :id"));
    query.bindValue(QStringLiteral(":id"), productId);
    return execQuery(query, error, QStringLiteral("No se pudo eliminar el producto"));
}

// ----------------------------------------------------------------- pedidos

std::vector<Order> InventoryRepository::queryOrders(const QString &whereClause,
                                                    int bindValue) const
{
    std::vector<Order> result;
    QSqlQuery query(QSqlDatabase::database(m_connectionName));
    query.prepare(QStringLiteral(R"(
        SELECT o.id, o.customer_id, c.name AS customer_name, o.status, o.created_at,
               COALESCE(SUM(oi.quantity), 0) AS item_count,
               COALESCE(SUM(oi.quantity * oi.unit_price), 0) AS total
        FROM orders o
        JOIN customers c ON c.id = o.customer_id
        LEFT JOIN order_items oi ON oi.order_id = o.id
        %1
        GROUP BY o.id
        ORDER BY o.created_at DESC, o.id DESC)")
                      .arg(whereClause));
    if (!whereClause.isEmpty())
        query.bindValue(0, bindValue);
    if (query.exec()) {
        while (query.next())
            result.push_back(orderFromQuery(query));
    }
    return result;
}

std::vector<Order> InventoryRepository::orders() const
{
    return queryOrders(QString(), 0);
}

std::vector<Order> InventoryRepository::ordersForCustomer(int customerId) const
{
    return queryOrders(QStringLiteral("WHERE o.customer_id = ?"), customerId);
}

std::vector<OrderItem> InventoryRepository::orderItems(int orderId) const
{
    std::vector<OrderItem> result;
    QSqlQuery query(QSqlDatabase::database(m_connectionName));
    query.prepare(QStringLiteral(R"(
        SELECT oi.id, oi.order_id, oi.product_id, p.name AS product_name,
               p.sku AS product_sku, oi.quantity, oi.unit_price
        FROM order_items oi
        JOIN products p ON p.id = oi.product_id
        WHERE oi.order_id = :order_id
        ORDER BY oi.id)"));
    query.bindValue(QStringLiteral(":order_id"), orderId);
    if (query.exec()) {
        while (query.next()) {
            OrderItem item;
            item.id = query.value(QStringLiteral("id")).toInt();
            item.orderId = query.value(QStringLiteral("order_id")).toInt();
            item.productId = query.value(QStringLiteral("product_id")).toInt();
            item.productName = query.value(QStringLiteral("product_name")).toString();
            item.productSku = query.value(QStringLiteral("product_sku")).toString();
            item.quantity = query.value(QStringLiteral("quantity")).toInt();
            item.unitPrice = query.value(QStringLiteral("unit_price")).toDouble();
            result.push_back(item);
        }
    }
    return result;
}

bool InventoryRepository::createOrder(int customerId,
                                      const std::vector<OrderDraftItem> &items,
                                      int *newOrderId, QString *error)
{
    if (customerId <= 0) {
        setError(error, QStringLiteral("Selecciona un cliente para el pedido."));
        return false;
    }
    // Agrupa líneas repetidas del mismo producto.
    std::map<int, int> quantities;
    for (const OrderDraftItem &item : items) {
        if (item.productId <= 0 || item.quantity <= 0) {
            setError(error, QStringLiteral("Cada línea necesita un producto y una cantidad mayor que cero."));
            return false;
        }
        quantities[item.productId] += item.quantity;
    }
    if (quantities.empty()) {
        setError(error, QStringLiteral("El pedido necesita al menos una línea."));
        return false;
    }

    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    if (!db.transaction()) {
        setError(error, db.lastError().text());
        return false;
    }
    const auto rollback = [&db](QString *err, const QString &message) {
        db.rollback();
        setError(err, message);
        return false;
    };

    // Valida stock y captura el precio vigente de cada producto.
    std::map<int, Product> catalog;
    for (const auto &[productId, quantity] : quantities) {
        const auto found = product(productId);
        if (!found)
            return rollback(error, QStringLiteral("Uno de los productos ya no existe."));
        if (found->stock < quantity) {
            return rollback(error,
                            QStringLiteral("Stock insuficiente de «%1»: quedan %2 y se pidieron %3.")
                                .arg(found->name)
                                .arg(found->stock)
                                .arg(quantity));
        }
        catalog.emplace(productId, *found);
    }

    QSqlQuery insertOrder(db);
    insertOrder.prepare(QStringLiteral(
        "INSERT INTO orders (customer_id, status, created_at) VALUES (:customer, 'Pendiente', :created)"));
    insertOrder.bindValue(QStringLiteral(":customer"), customerId);
    insertOrder.bindValue(QStringLiteral(":created"),
                          QDateTime::currentDateTimeUtc().toString(Qt::ISODate));
    if (!insertOrder.exec())
        return rollback(error, QStringLiteral("No se pudo crear el pedido: %1")
                                   .arg(insertOrder.lastError().text()));
    const int orderId = insertOrder.lastInsertId().toInt();

    for (const auto &[productId, quantity] : quantities) {
        QSqlQuery insertItem(db);
        insertItem.prepare(QStringLiteral(
            "INSERT INTO order_items (order_id, product_id, quantity, unit_price) "
            "VALUES (:order, :product, :quantity, :price)"));
        insertItem.bindValue(QStringLiteral(":order"), orderId);
        insertItem.bindValue(QStringLiteral(":product"), productId);
        insertItem.bindValue(QStringLiteral(":quantity"), quantity);
        insertItem.bindValue(QStringLiteral(":price"), catalog.at(productId).price);
        if (!insertItem.exec())
            return rollback(error, insertItem.lastError().text());

        QSqlQuery deduct(db);
        deduct.prepare(QStringLiteral(
            "UPDATE products SET stock = stock - :quantity WHERE id = :id AND stock >= :quantity"));
        deduct.bindValue(QStringLiteral(":quantity"), quantity);
        deduct.bindValue(QStringLiteral(":id"), productId);
        if (!deduct.exec() || deduct.numRowsAffected() != 1)
            return rollback(error, QStringLiteral("Stock insuficiente para completar el pedido."));
    }

    if (!db.commit())
        return rollback(error, db.lastError().text());
    if (newOrderId)
        *newOrderId = orderId;
    return true;
}

bool InventoryRepository::setOrderStatus(int orderId, const QString &status, QString *error)
{
    const auto &valid = orderStatuses();
    if (std::find(valid.begin(), valid.end(), status) == valid.end()) {
        setError(error, QStringLiteral("Estado de pedido no válido: %1").arg(status));
        return false;
    }

    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    QSqlQuery current(db);
    current.prepare(QStringLiteral("SELECT status FROM orders WHERE id = :id"));
    current.bindValue(QStringLiteral(":id"), orderId);
    if (!current.exec() || !current.next()) {
        setError(error, QStringLiteral("El pedido ya no existe."));
        return false;
    }
    const QString previous = current.value(0).toString();
    if (previous == status)
        return true;

    if (!db.transaction()) {
        setError(error, db.lastError().text());
        return false;
    }
    const auto rollback = [&db](QString *err, const QString &message) {
        db.rollback();
        setError(err, message);
        return false;
    };

    const bool cancelling = status == QLatin1String(kCancelled);
    const bool reactivating = previous == QLatin1String(kCancelled) && !cancelling;
    if (cancelling || reactivating) {
        for (const OrderItem &item : orderItems(orderId)) {
            QSqlQuery adjust(db);
            if (cancelling) {
                adjust.prepare(QStringLiteral(
                    "UPDATE products SET stock = stock + :quantity WHERE id = :id"));
            } else {
                adjust.prepare(QStringLiteral(
                    "UPDATE products SET stock = stock - :quantity "
                    "WHERE id = :id AND stock >= :quantity"));
            }
            adjust.bindValue(QStringLiteral(":quantity"), item.quantity);
            adjust.bindValue(QStringLiteral(":id"), item.productId);
            if (!adjust.exec() || adjust.numRowsAffected() != 1) {
                return rollback(error, QStringLiteral(
                                           "Stock insuficiente de «%1» para reactivar el pedido.")
                                           .arg(item.productName));
            }
        }
    }

    QSqlQuery update(db);
    update.prepare(QStringLiteral("UPDATE orders SET status = :status WHERE id = :id"));
    update.bindValue(QStringLiteral(":status"), status);
    update.bindValue(QStringLiteral(":id"), orderId);
    if (!update.exec())
        return rollback(error, update.lastError().text());
    if (!db.commit())
        return rollback(error, db.lastError().text());
    return true;
}

bool InventoryRepository::deleteOrder(int orderId, QString *error)
{
    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    QSqlQuery current(db);
    current.prepare(QStringLiteral("SELECT status FROM orders WHERE id = :id"));
    current.bindValue(QStringLiteral(":id"), orderId);
    if (!current.exec() || !current.next()) {
        setError(error, QStringLiteral("El pedido ya no existe."));
        return false;
    }
    const bool wasCancelled = current.value(0).toString() == QLatin1String(kCancelled);

    if (!db.transaction()) {
        setError(error, db.lastError().text());
        return false;
    }
    // Repone el stock salvo que el pedido ya estuviera cancelado
    // (la cancelación ya lo repuso en su momento).
    if (!wasCancelled) {
        for (const OrderItem &item : orderItems(orderId)) {
            QSqlQuery restock(db);
            restock.prepare(QStringLiteral(
                "UPDATE products SET stock = stock + :quantity WHERE id = :id"));
            restock.bindValue(QStringLiteral(":quantity"), item.quantity);
            restock.bindValue(QStringLiteral(":id"), item.productId);
            if (!restock.exec()) {
                db.rollback();
                setError(error, restock.lastError().text());
                return false;
            }
        }
    }
    QSqlQuery removeItems(db);
    removeItems.prepare(QStringLiteral("DELETE FROM order_items WHERE order_id = :id"));
    removeItems.bindValue(QStringLiteral(":id"), orderId);
    QSqlQuery removeOrder(db);
    removeOrder.prepare(QStringLiteral("DELETE FROM orders WHERE id = :id"));
    removeOrder.bindValue(QStringLiteral(":id"), orderId);
    if (!removeItems.exec() || !removeOrder.exec()) {
        db.rollback();
        setError(error, removeOrder.lastError().text());
        return false;
    }
    if (!db.commit()) {
        db.rollback();
        setError(error, db.lastError().text());
        return false;
    }
    return true;
}

// ------------------------------------------------------------------- panel

DashboardStats InventoryRepository::stats() const
{
    DashboardStats stats;
    QSqlQuery query(QSqlDatabase::database(m_connectionName));
    if (query.exec(QStringLiteral(R"(
            SELECT (SELECT COUNT(*) FROM customers),
                   (SELECT COUNT(*) FROM products),
                   (SELECT COUNT(*) FROM orders),
                   (SELECT COUNT(*) FROM orders WHERE status = 'Pendiente'),
                   (SELECT COALESCE(SUM(oi.quantity * oi.unit_price), 0)
                      FROM order_items oi
                      JOIN orders o ON o.id = oi.order_id
                     WHERE o.status <> 'Cancelado'))"))
        && query.next()) {
        stats.customerCount = query.value(0).toInt();
        stats.productCount = query.value(1).toInt();
        stats.orderCount = query.value(2).toInt();
        stats.pendingOrderCount = query.value(3).toInt();
        stats.revenue = query.value(4).toDouble();
    }
    return stats;
}

std::vector<Product> InventoryRepository::lowStockProducts(int threshold, int limit) const
{
    std::vector<Product> result;
    QSqlQuery query(QSqlDatabase::database(m_connectionName));
    query.prepare(QStringLiteral(
        "SELECT * FROM products WHERE stock <= :threshold ORDER BY stock ASC, name LIMIT :limit"));
    query.bindValue(QStringLiteral(":threshold"), threshold);
    query.bindValue(QStringLiteral(":limit"), limit);
    if (query.exec()) {
        while (query.next())
            result.push_back(productFromQuery(query));
    }
    return result;
}

std::vector<Order> InventoryRepository::recentOrders(int limit) const
{
    std::vector<Order> all = orders();
    if (static_cast<int>(all.size()) > limit)
        all.resize(static_cast<std::size_t>(limit));
    return all;
}

} // namespace labase
