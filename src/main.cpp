// SPDX-License-Identifier: GPL-2.0-only
#include "repository.h"
#include "store.h"

#include <QCoreApplication>
#include <QDir>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QTextStream>

#include <cmath>

namespace {

struct Options {
    bool smokeTest = false;
    bool help = false;
    QString databasePath;
};

Options parseOptions(int argc, char *argv[])
{
    Options options;
    for (int i = 1; i < argc; ++i) {
        const QString arg = QString::fromLocal8Bit(argv[i]);
        if (arg == QStringLiteral("--smoke-test")) {
            options.smokeTest = true;
        } else if (arg == QStringLiteral("--help") || arg == QStringLiteral("-h")) {
            options.help = true;
        } else if (arg == QStringLiteral("--database") && i + 1 < argc) {
            options.databasePath = QString::fromLocal8Bit(argv[++i]);
        } else if (arg.startsWith(QStringLiteral("--database="))) {
            options.databasePath = arg.mid(QStringLiteral("--database=").size());
        }
    }
    return options;
}

void printUsage()
{
    QTextStream out(stdout);
    out << "La Base — gestión de clientes, productos y pedidos\n\n"
        << "Uso: la-base [opciones]\n"
        << "  --database <ruta>   Usa una base de datos SQLite en esa ruta.\n"
        << "  --smoke-test        Inicializa una BD temporal, verifica operaciones\n"
        << "                      básicas y sale con código 0 si todo va bien.\n"
        << "  -h, --help          Muestra esta ayuda.\n";
}

// Verificación de extremo a extremo de la capa de datos, sin interfaz
// gráfica: sirve para CI y para comprobar una instalación.
int runSmokeTest(const QString &requestedPath)
{
    QTextStream out(stdout);
    QTemporaryDir tempDir;
    QString path = requestedPath;
    if (path.isEmpty()) {
        if (!tempDir.isValid()) {
            out << "SMOKE-TEST FALLO: no se pudo crear el directorio temporal\n";
            return 1;
        }
        path = tempDir.filePath(QStringLiteral("smoke.db"));
    }

    int failures = 0;
    const auto check = [&out, &failures](bool condition, const QString &label) {
        out << (condition ? "  ok   " : "  FALLO") << ' ' << label << '\n';
        if (!condition)
            ++failures;
    };

    labase::InventoryRepository repo;
    QString error;
    check(repo.open(path, &error), QStringLiteral("abrir y sembrar la base de datos %1").arg(error));
    if (!repo.isOpen())
        return 1;
    check(!repo.customers().empty(), QStringLiteral("hay clientes de ejemplo"));
    check(!repo.products().empty(), QStringLiteral("hay productos de ejemplo"));

    labase::Customer customer{0, QStringLiteral("Cliente Smoke"), QString(), QString(),
                              QString(), QString(), QString()};
    check(repo.saveCustomer(customer, &error) && customer.id > 0,
          QStringLiteral("crear cliente"));
    labase::Product product{0, QStringLiteral("SMOKE-1"), QStringLiteral("Producto Smoke"),
                            QStringLiteral("Pruebas"), QString(), 100.0, 5};
    check(repo.saveProduct(product, &error) && product.id > 0,
          QStringLiteral("crear producto"));

    int orderId = 0;
    check(repo.createOrder(customer.id, {{product.id, 2}}, &orderId, &error) && orderId > 0,
          QStringLiteral("crear pedido de 2 unidades"));
    const auto afterOrder = repo.product(product.id);
    check(afterOrder && afterOrder->stock == 3, QStringLiteral("el stock se descontó (5 -> 3)"));

    const auto items = repo.orderItems(orderId);
    check(items.size() == 1 && std::abs(items.front().lineTotal() - 200.0) < 0.001,
          QStringLiteral("el total de la línea es 200"));

    check(!repo.createOrder(customer.id, {{product.id, 99}}, nullptr, &error),
          QStringLiteral("un pedido sin stock suficiente se rechaza"));
    const auto afterReject = repo.product(product.id);
    check(afterReject && afterReject->stock == 3,
          QStringLiteral("el rechazo no alteró el stock"));

    check(repo.deleteOrder(orderId, &error), QStringLiteral("eliminar el pedido"));
    const auto afterDelete = repo.product(product.id);
    check(afterDelete && afterDelete->stock == 5,
          QStringLiteral("eliminar repuso el stock (3 -> 5)"));

    out << (failures == 0 ? "SMOKE-TEST OK\n" : "SMOKE-TEST CON FALLOS\n");
    return failures == 0 ? 0 : 1;
}

} // namespace

int main(int argc, char *argv[])
{
    const Options options = parseOptions(argc, argv);
    if (options.help) {
        printUsage();
        return 0;
    }
    if (options.smokeTest) {
        QCoreApplication app(argc, argv);
        QCoreApplication::setOrganizationName(QStringLiteral("LaBase"));
        QCoreApplication::setApplicationName(QStringLiteral("La Base"));
        return runSmokeTest(options.databasePath);
    }

    QGuiApplication app(argc, argv);
    QCoreApplication::setOrganizationName(QStringLiteral("LaBase"));
    QCoreApplication::setOrganizationDomain(QStringLiteral("org.labase"));
    QCoreApplication::setApplicationName(QStringLiteral("La Base"));
    QGuiApplication::setApplicationDisplayName(QStringLiteral("La Base"));
    QGuiApplication::setDesktopFileName(QStringLiteral("org.labase.LaBase"));

    QString databasePath = options.databasePath;
    if (databasePath.isEmpty()) {
        const QString dataDir =
            QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
        QDir().mkpath(dataDir);
        databasePath = QDir(dataDir).filePath(QStringLiteral("la-base.db"));
    }

    InventoryStore store;
    QString error;
    if (!store.openDatabase(databasePath, &error)) {
        QTextStream(stderr) << "La Base: " << error << '\n';
        return 1;
    }

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("store"), &store);
    QObject::connect(
        &engine, &QQmlApplicationEngine::objectCreationFailed, &app,
        []() { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.load(QUrl(QStringLiteral("qrc:/qt/qml/LaBase/qml/Main.qml")));
    if (engine.rootObjects().isEmpty())
        return 1;
    return QGuiApplication::exec();
}
