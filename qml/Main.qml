// SPDX-License-Identifier: GPL-2.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: window
    width: 1280
    height: 820
    minimumWidth: 900
    minimumHeight: 600
    visible: true
    title: "La Base"
    color: Theme.background

    property int currentPage: 0
    readonly property var pages: [
        { "title": "Panel", "subtitle": "Resumen de tu negocio" },
        { "title": "Clientes", "subtitle": "Directorio y pedidos por cliente" },
        { "title": "Productos", "subtitle": "Catálogo, precios y stock" },
        { "title": "Pedidos", "subtitle": "Ventas y su estado" }
    ]

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // ------------------------------------------------------ barra lateral
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 232
            color: Theme.sidebar

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 6

                RowLayout {
                    spacing: 10
                    Rectangle {
                        width: 38
                        height: 38
                        radius: 9
                        color: Theme.accent
                        Label {
                            anchors.centerIn: parent
                            text: "B"
                            color: "white"
                            font.pixelSize: 20
                            font.weight: Font.Bold
                        }
                    }
                    ColumnLayout {
                        spacing: 0
                        Label {
                            text: "La Base"
                            color: "white"
                            font.pixelSize: 19
                            font.weight: Font.DemiBold
                        }
                        Label {
                            text: "Inventario y ventas"
                            color: Theme.sidebarText
                            font.pixelSize: 12
                        }
                    }
                }

                Item { Layout.preferredHeight: 18 }

                Repeater {
                    model: window.pages
                    delegate: Rectangle {
                        required property int index
                        required property var modelData
                        Layout.fillWidth: true
                        height: 44
                        radius: 8
                        color: window.currentPage === index ? Theme.sidebarActive : "transparent"

                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            text: modelData.title
                            color: window.currentPage === index ? "white" : Theme.sidebarText
                            font.pixelSize: 15
                            font.weight: window.currentPage === index ? Font.DemiBold : Font.Normal
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: window.currentPage = index
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                Label {
                    Layout.fillWidth: true
                    text: "Datos guardados localmente\nen SQLite"
                    color: Theme.sidebarText
                    font.pixelSize: 12
                    lineHeight: 1.3
                }
            }
        }

        // ------------------------------------------------------------ contenido
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            Rectangle {
                Layout.fillWidth: true
                height: 72
                color: Theme.surface
                border.color: Theme.border

                ColumnLayout {
                    anchors.left: parent.left
                    anchors.leftMargin: 24
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Label {
                        text: window.pages[window.currentPage].title
                        color: Theme.text
                        font.pixelSize: 22
                        font.weight: Font.DemiBold
                    }
                    Label {
                        text: window.pages[window.currentPage].subtitle
                        color: Theme.textMuted
                        font.pixelSize: 13
                    }
                }
            }

            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: window.currentPage

                DashboardPage {}
                CustomersPage {}
                ProductsPage {}
                OrdersPage {}
            }
        }
    }
}
