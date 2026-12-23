# La Base

**La Base** es una aplicación de escritorio para Linux que gestiona clientes,
productos y pedidos de un negocio pequeño: panel con indicadores, patrón
maestro/detalle, búsqueda, formularios de alta y edición, y persistencia
local en SQLite. Está escrita desde cero en **C++23** con **Qt 6 / QML**
(Qt Quick Controls) y CMake.

> Capturas: todavía no hay capturas en el repositorio; se añadirán cuando la
> interfaz se estabilice.

## Funcionalidades

- **Panel**: ingresos (sin pedidos cancelados), totales de clientes,
  productos y pedidos pendientes, productos con stock bajo y pedidos
  recientes.
- **Clientes**: lista con búsqueda, ficha de detalle, crear/editar/eliminar
  y pedidos de cada cliente.
- **Productos**: lista con búsqueda por nombre, SKU o categoría; ficha con
  precio, stock y valor en inventario; crear/editar/eliminar.
- **Pedidos**: lista con búsqueda y filtro por estado, detalle con líneas y
  total, creación con varias líneas, cambio de estado y eliminación.
  - Al crear un pedido, el stock se descuenta en una transacción y se
    rechaza si alguna línea supera el stock disponible (no se guarda nada).
  - Cancelar un pedido repone su stock; reactivarlo lo vuelve a descontar.
  - Eliminar un pedido repone su stock, salvo que ya estuviera cancelado
    (la cancelación ya lo había repuesto).
  - No se puede eliminar un cliente con pedidos ni un producto que aparezca
    en pedidos, para conservar el historial.
- **Datos**: SQLite en la ruta estándar de datos de la aplicación
  (`QStandardPaths::AppDataLocation`, típicamente
  `~/.local/share/LaBase/La Base/la-base.db`). Si la base está vacía se
  siembran datos ficticios de ejemplo.

## Requisitos

- Compilador con soporte de C++23 (GCC 13 o posterior, o Clang reciente)
- CMake 3.21 o posterior
- Qt 6.4 o posterior: Core, Gui, Qml, Quick, QuickControls2, Sql (con el
  driver SQLite) y Test para los tests

## Compilar y ejecutar

### Arch Linux

```bash
sudo pacman -S --needed base-devel cmake ninja qt6-base qt6-declarative
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build
./build/la-base
```

### Debian / Ubuntu

```bash
sudo apt install build-essential cmake ninja-build \
    qt6-base-dev qt6-declarative-dev libqt6sql6-sqlite \
    qml6-module-qtquick qml6-module-qtquick-controls \
    qml6-module-qtquick-layouts qml6-module-qtquick-window
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build
./build/la-base
```

### Linux genérico

Instala Qt 6 (por ejemplo con el instalador oficial de Qt o el gestor de
paquetes de tu distribución), asegúrate de que CMake lo encuentra
(`-DCMAKE_PREFIX_PATH=/ruta/a/Qt/6.x/gcc_64` si hace falta) y compila igual
que arriba.

### Instalar en el sistema

```bash
cmake --install build --prefix ~/.local
```

Esto instala el ejecutable `la-base`, el archivo
`org.labase.LaBase.desktop` y el icono `la-base.svg`.

## Opciones de línea de comandos

```
la-base [--database <ruta>] [--smoke-test] [--help]
```

- `--database <ruta>`: usa esa base de datos SQLite en lugar de la
  predeterminada (útil para pruebas o para llevar los datos en otra carpeta).
- `--smoke-test`: inicializa una base temporal, verifica operaciones básicas
  (semilla, CRUD, descuento y reposición de stock, rechazo por stock
  insuficiente) y sale con código 0 si todo va bien. Pensado para CI.

## Tests

```bash
cmake -S . -B build -G Ninja
cmake --build build
ctest --test-dir build --output-on-failure
```

Los tests (`tests/test_repository.cpp`, con Qt Test) cubren la capa de
datos: datos semilla, CRUD de clientes, unicidad de SKU, total de pedido,
descuento de stock, rechazo atómico por stock insuficiente y reposición al
cancelar/eliminar. CTest también ejecuta el `--smoke-test`.

## Estructura del proyecto

```
src/
  models.h        Entidades de dominio (Customer, Product, Order…)
  repository.*    Capa de datos SQLite (patrón repository, transacciones)
  store.*         View-model QObject expuesto a QML como "store"
  main.cpp        Arranque, CLI y smoke-test
qml/
  Main.qml        Shell con navegación lateral
  DashboardPage.qml / CustomersPage.qml / ProductsPage.qml / OrdersPage.qml
  Theme.qml       Paleta y medidas compartidas (singleton)
tests/            Tests de la capa de datos (Qt Test)
packaging/        Archivo .desktop e icono SVG propio
```

## Origen y licencia

La Base está **inspirada en el
[VanArsdel Inventory Sample](https://github.com/microsoft/InventorySample) de
Microsoft**, una muestra UWP en C#/XAML de gestión de clientes, pedidos y
productos. Aquel proyecto original se distribuye bajo licencia **MIT**.

Esta recreación es código nuevo, escrito desde cero para Linux: no contiene
código C#/XAML ni imágenes del proyecto original, y los datos de ejemplo son
ficticios y propios.

El código de **La Base** se distribuye bajo la licencia **GNU GPL versión 2**
(identificador SPDX: `GPL-2.0-only`). Consulta el archivo
[LICENSE](LICENSE) para el texto completo.
