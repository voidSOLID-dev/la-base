pragma Singleton
// SPDX-License-Identifier: GPL-2.0-only

import QtQuick

// Paleta y medidas compartidas. Diseño propio, inspirado en el lenguaje
// visual de escritorio moderno (superficies claras, acento azul).
QtObject {
    readonly property color background: "#f3f5f9"
    readonly property color surface: "#ffffff"
    readonly property color sidebar: "#17233b"
    readonly property color sidebarText: "#c7d2e8"
    readonly property color sidebarActive: "#24365c"
    readonly property color text: "#1b2434"
    readonly property color textMuted: "#66738c"
    readonly property color border: "#dde3ee"
    readonly property color accent: "#2563eb"
    readonly property color accentHover: "#1d4fd0"
    readonly property color danger: "#d92d20"
    readonly property color warning: "#b54708"
    readonly property color warningSurface: "#fffaeb"
    readonly property color success: "#027a48"
    readonly property color successSurface: "#ecfdf3"
    readonly property color infoSurface: "#eff4ff"
    readonly property color neutralSurface: "#f2f4f7"

    readonly property int radius: 10
    readonly property int spacing: 16

    function statusColors(status) {
        switch (status) {
        case "Pendiente":
            return { "fg": warning, "bg": warningSurface };
        case "Enviado":
            return { "fg": accent, "bg": infoSurface };
        case "Entregado":
            return { "fg": success, "bg": successSurface };
        default:
            return { "fg": textMuted, "bg": neutralSurface };
        }
    }
}
