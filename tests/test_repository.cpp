// SPDX-License-Identifier: GPL-2.0-only
#include "repository.h"

#include <QTemporaryDir>
#include <QtTest>

#include <algorithm>
#include <memory>

using namespace labase;

class TestRepository : public QObject {
    Q_OBJECT

private slots:
    void init()
    {
        m_dir = std::make_unique<QTemporaryDir>();
        QVERIFY(m_dir->isValid());
        m_repo = std::make_unique<InventoryRepository>();
        QString error;
        QVERIFY2(m_repo->open(m_dir->filePath(QStringLiteral("test.db")), &error),
                 qPrintable(error));
    }

    void cleanup()
    {
        m_repo.reset();
        m_dir.reset();
    }

    void seedDataIsCreated()
    {
        QVERIFY(!m_repo->customers().empty());
        QVERIFY(!m_repo->products().empty());
        QVERIFY(m_repo->stats().revenue > 0);
    }

    void customerCrud()
    {
        Customer customer{0, QStringLiteral("Ada Lovelace"), QStringLiteral("Analytical Engines"),
                          QStringLiteral("ada@example.org"), QString(), QString(),
                          QStringLiteral("Londres")};
        QString error;
        QVERIFY2(m_repo->saveCustomer(customer, &error), qPrintable(error));
        QVERIFY(customer.id > 0);

        customer.city = QStringLiteral("Oxford");
        QVERIFY(m_repo->saveCustomer(customer, &error));

        QVERIFY(m_repo->deleteCustomer(customer.id, &error));
        const auto remaining = m_repo->customers();
        QVERIFY(std::none_of(remaining.begin(), remaining.end(),
                             [&](const Customer &c) { return c.id == customer.id; }));
    }

    void productSkuMustBeUnique()
    {
        Product product{0, QStringLiteral("LB-1001"), QStringLiteral("Duplicado"),
                        QString(), QString(), 10.0, 1};
        QString error;
        QVERIFY(!m_repo->saveProduct(product, &error));
        QVERIFY(!error.isEmpty());
    }

    void orderDeductsStockAndTotals()
    {
        Customer customer{0, QStringLiteral("Cliente Test"), QString(), QString(),
                          QString(), QString(), QString()};
        QVERIFY(m_repo->saveCustomer(customer));
        Product product{0, QStringLiteral("TEST-1"), QStringLiteral("Widget"),
                        QStringLiteral("Pruebas"), QString(), 25.50, 10};
        QVERIFY(m_repo->saveProduct(product));

        int orderId = 0;
        QString error;
        QVERIFY2(m_repo->createOrder(customer.id, {{product.id, 4}}, &orderId, &error),
                 qPrintable(error));
        QCOMPARE(m_repo->product(product.id)->stock, 6);

        const auto items = m_repo->orderItems(orderId);
        QCOMPARE(items.size(), std::size_t{1});
        QCOMPARE(items.front().lineTotal(), 102.0);

        const auto orders = m_repo->ordersForCustomer(customer.id);
        QCOMPARE(orders.size(), std::size_t{1});
        QCOMPARE(orders.front().total, 102.0);
        QCOMPARE(orders.front().itemCount, 4);
    }

    void orderWithInsufficientStockIsRejectedAtomically()
    {
        Customer customer{0, QStringLiteral("Cliente Test"), QString(), QString(),
                          QString(), QString(), QString()};
        QVERIFY(m_repo->saveCustomer(customer));
        Product scarce{0, QStringLiteral("TEST-2"), QStringLiteral("Escaso"),
                       QString(), QString(), 10.0, 2};
        Product plenty{0, QStringLiteral("TEST-3"), QStringLiteral("Abundante"),
                       QString(), QString(), 10.0, 50};
        QVERIFY(m_repo->saveProduct(scarce));
        QVERIFY(m_repo->saveProduct(plenty));

        QString error;
        QVERIFY(!m_repo->createOrder(customer.id,
                                     {{plenty.id, 5}, {scarce.id, 3}}, nullptr, &error));
        QVERIFY(!error.isEmpty());
        // Nada se descontó ni se guardó el pedido.
        QCOMPARE(m_repo->product(plenty.id)->stock, 50);
        QCOMPARE(m_repo->product(scarce.id)->stock, 2);
        QVERIFY(m_repo->ordersForCustomer(customer.id).empty());
    }

    void cancelAndDeleteRestock()
    {
        Customer customer{0, QStringLiteral("Cliente Test"), QString(), QString(),
                          QString(), QString(), QString()};
        QVERIFY(m_repo->saveCustomer(customer));
        Product product{0, QStringLiteral("TEST-4"), QStringLiteral("Widget"),
                        QString(), QString(), 10.0, 10};
        QVERIFY(m_repo->saveProduct(product));

        int orderId = 0;
        QVERIFY(m_repo->createOrder(customer.id, {{product.id, 3}}, &orderId));
        QCOMPARE(m_repo->product(product.id)->stock, 7);

        // Cancelar repone; reactivar vuelve a descontar.
        QVERIFY(m_repo->setOrderStatus(orderId, QStringLiteral("Cancelado")));
        QCOMPARE(m_repo->product(product.id)->stock, 10);
        QVERIFY(m_repo->setOrderStatus(orderId, QStringLiteral("Pendiente")));
        QCOMPARE(m_repo->product(product.id)->stock, 7);

        // Eliminar un pedido activo repone el stock.
        QVERIFY(m_repo->deleteOrder(orderId));
        QCOMPARE(m_repo->product(product.id)->stock, 10);
    }

    void deletingReferencedRecordsIsBlocked()
    {
        const auto orders = m_repo->orders();
        QVERIFY(!orders.empty());
        QString error;
        QVERIFY(!m_repo->deleteCustomer(orders.front().customerId, &error));
        const auto items = m_repo->orderItems(orders.front().id);
        QVERIFY(!items.empty());
        QVERIFY(!m_repo->deleteProduct(items.front().productId, &error));
    }

private:
    std::unique_ptr<QTemporaryDir> m_dir;
    std::unique_ptr<InventoryRepository> m_repo;
};

QTEST_MAIN(TestRepository)
#include "test_repository.moc"
