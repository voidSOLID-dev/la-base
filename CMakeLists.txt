# SPDX-License-Identifier: GPL-2.0-only
cmake_minimum_required(VERSION 3.21)

project(la-base
    VERSION 0.1.0
    DESCRIPTION "La Base — gestión de clientes, productos y pedidos para Linux"
    LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

find_package(Qt6 6.4 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 Sql)
qt_standard_project_setup()

# Capa de datos + view-model, compartida entre la app y los tests.
add_library(la-base-core STATIC
    src/models.h
    src/repository.h
    src/repository.cpp
    src/store.h
    src/store.cpp
)
target_include_directories(la-base-core PUBLIC src)
target_link_libraries(la-base-core PUBLIC Qt6::Core Qt6::Sql)

qt_add_executable(la-base
    src/main.cpp
)

set_source_files_properties(qml/Theme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

qt_add_qml_module(la-base
    URI LaBase
    VERSION 1.0
    RESOURCE_PREFIX /qt/qml
    QML_FILES
        qml/Main.qml
        qml/Theme.qml
        qml/StatCard.qml
        qml/EmptyState.qml
        qml/StatusChip.qml
        qml/ConfirmDialog.qml
        qml/ErrorDialog.qml
        qml/DashboardPage.qml
        qml/CustomersPage.qml
        qml/ProductsPage.qml
        qml/OrdersPage.qml
)

target_link_libraries(la-base PRIVATE
    la-base-core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::QuickControls2
)

include(GNUInstallDirs)
install(TARGETS la-base RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES packaging/org.labase.LaBase.desktop
        DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES packaging/icons/la-base.svg
        DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)

option(LA_BASE_BUILD_TESTS "Compilar los tests" ON)
if(LA_BASE_BUILD_TESTS)
    enable_testing()
    find_package(Qt6 6.4 REQUIRED COMPONENTS Test)
    qt_add_executable(test_repository tests/test_repository.cpp)
    target_link_libraries(test_repository PRIVATE la-base-core Qt6::Test)
    add_test(NAME repository COMMAND test_repository)
    add_test(NAME smoke-test COMMAND la-base --smoke-test)
endif()
