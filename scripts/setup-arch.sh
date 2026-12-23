#!/usr/bin/env bash
# La Base — configuración de una máquina Arch Linux para trabajar con el repo.
#
# Uso:
#   ./setup-arch.sh
#
# Es interactivo e idempotente: confirma cada paso antes de ejecutarlo,
# si algo falla muestra un diagnóstico y permite reintentarlo con Enter,
# saltarlo con "s" o salir con "q". Se puede correr las veces que sea:
# lo que ya esté hecho se detecta y no se repite.
#
# Variables opcionales:
#   LA_BASE_DIR   Carpeta del clon (por defecto: ~/Code/la-base)
#   LA_BASE_REPO  URL SSH del repositorio
#
# Licencia: GPL-2.0-only (igual que el resto de La Base).

set -u

REPO_URL="${LA_BASE_REPO:-git@github.com:voidSOLID-dev/la-base.git}"
PROJECT_DIR="${LA_BASE_DIR:-$HOME/Code/la-base}"
PACKAGES=(base-devel git gdb cmake ninja qt6-base qt6-declarative openssh)
LOG_FILE="$HOME/Code/la-base-setup.log"
SSH_KEY="$HOME/.ssh/id_ed25519"

# ---------------------------------------------------------------------------
# Salida y registro
# ---------------------------------------------------------------------------
if [[ -t 1 ]]; then
    C_OK=$'\033[32m'; C_WARN=$'\033[33m'; C_ERR=$'\033[31m'
    C_INFO=$'\033[36m'; C_BOLD=$'\033[1m'; C_OFF=$'\033[0m'
else
    C_OK=''; C_WARN=''; C_ERR=''; C_INFO=''; C_BOLD=''; C_OFF=''
fi

# Todo lo que se ve en pantalla queda también en el registro.
mkdir -p "$(dirname "$LOG_FILE")"
exec > >(tee -a "$LOG_FILE") 2>&1

info()  { printf '%s==>%s %s\n' "$C_INFO" "$C_OFF" "$*"; }
ok()    { printf '%s[ OK ]%s %s\n' "$C_OK" "$C_OFF" "$*"; }
warn()  { printf '%s[AVISO]%s %s\n' "$C_WARN" "$C_OFF" "$*"; }
error() { printf '%s[ERROR]%s %s\n' "$C_ERR" "$C_OFF" "$*"; }
hint()  { printf '       %s\n' "$*"; }

declare -a RESULTADOS=()
registrar() { RESULTADOS+=("$1|$2"); }  # estado|descripción

# Pregunta con respuesta por defecto. Uso: preguntar "texto" "defecto"
preguntar() {
    local texto="$1" defecto="${2:-}" respuesta
    if [[ -n "$defecto" ]]; then
        read -r -p "$texto [$defecto]: " respuesta
        printf '%s' "${respuesta:-$defecto}"
    else
        read -r -p "$texto: " respuesta
        printf '%s' "$respuesta"
    fi
}

# Confirma un paso. Enter = ejecutar, s = saltar, q = salir.
# Devuelve 0 si se ejecuta, 1 si se salta.
confirmar_paso() {
    local titulo="$1" descripcion="$2" respuesta
    printf '\n%s--- %s ---%s\n' "$C_BOLD" "$titulo" "$C_OFF"
    hint "$descripcion"
    while true; do
        read -r -p "Enter = ejecutar, s = saltar, q = salir: " respuesta
        case "${respuesta,,}" in
            '') return 0 ;;
            s)  warn "Paso saltado: $titulo"; registrar "SALTADO" "$titulo"; return 1 ;;
            q)  warn "Saliendo por petición tuya. Puedes volver a correr el script cuando quieras."
                resumen; exit 0 ;;
            *)  warn "No entendí '$respuesta'. Enter, s o q." ;;
        esac
    done
}

# Tras un fallo: Enter = reintentar, s = saltar, q = salir.
# Devuelve 0 si se reintenta, 1 si se salta.
tras_fallo() {
    local respuesta
    while true; do
        read -r -p "Enter = reintentar, s = saltar este paso, q = salir: " respuesta
        case "${respuesta,,}" in
            '') return 0 ;;
            s)  return 1 ;;
            q)  warn "Saliendo. El registro quedó en $LOG_FILE"
                resumen; exit 1 ;;
            *)  warn "No entendí '$respuesta'. Enter, s o q." ;;
        esac
    done
}

# Ejecuta un paso con reintentos. Uso: ejecutar_paso "id" "título" función
ejecutar_paso() {
    local id="$1" titulo="$2" funcion="$3" intento=1
    while true; do
        info "Ejecutando: $titulo (intento $intento)"
        if "$funcion"; then
            ok "$titulo"
            registrar "OK" "$titulo"
            return 0
        fi
        error "Falló: $titulo"
        diagnostico "$id"
        if tras_fallo; then
            intento=$((intento + 1))
            continue
        fi
        warn "Paso saltado tras el fallo: $titulo"
        registrar "FALLÓ" "$titulo"
        return 1
    done
}

# Diagnósticos según el paso que falló.
diagnostico() {
    case "$1" in
        paquetes)
            hint "Posibles causas:"
            if [[ -e /var/lib/pacman/db.lck ]]; then
                hint "- Hay un bloqueo de pacman (/var/lib/pacman/db.lck): otro pacman está corriendo"
                hint "  o uno anterior se cerró mal. Si estás seguro de que no corre ninguno,"
                hint "  bórralo con: sudo rm /var/lib/pacman/db.lck"
            fi
            hint "- Sin conexión a internet o espejos caídos: prueba 'ping -c1 archlinux.org'"
            hint "  y revisa /etc/pacman.d/mirrorlist."
            hint "- Contraseña de sudo incorrecta o tu usuario no está en el grupo wheel."
            hint "- Conflictos de paquetes: lee el mensaje de pacman arriba; suele pedir"
            hint "  confirmar un reemplazo, respóndele que sí."
            ;;
        git-identidad)
            hint "Revisa que el correo tenga formato válido (algo@dominio). Si no quieres"
            hint "exponer tu correo, usa el noreply de GitHub: Settings > Emails."
            ;;
        ssh)
            hint "Posibles causas:"
            hint "- La llave pública todavía no está en GitHub: Settings > SSH and GPG keys"
            hint "  > New SSH key, pega la línea completa que mostró el script."
            hint "- Pegaste la llave privada o una línea cortada: debe empezar con ssh-ed25519."
            hint "- La llave tiene contraseña (passphrase) y no la escribiste o está mal:"
            hint "  cuando la pida, escríbela aunque no se vea nada en pantalla y pulsa Enter."
            hint "  Si la olvidaste, borra el par (~/.ssh/id_ed25519*), borra la llave en"
            hint "  GitHub y reintenta: se crea una nueva (puedes dejarla sin contraseña)."
            hint "- Sin conexión: prueba 'ssh -vT git@github.com' para ver el detalle."
            ;;
        clon)
            hint "Posibles causas:"
            hint "- 'Permission denied (publickey)': la llave SSH no está en GitHub o no es"
            hint "  la de esta máquina. Vuelve al paso de SSH."
            hint "- 'Repository not found': el repo es voidSOLID-dev/la-base; con SSH, GitHub"
            hint "  responde eso también cuando la llave no tiene acceso."
            hint "- La carpeta destino existe y no está vacía, o hay cambios locales sin"
            hint "  guardar que impiden el pull: revisa con 'git -C \"$PROJECT_DIR\" status'."
            ;;
        configurar|compilar)
            hint "Posibles causas:"
            hint "- Falta Qt 6 o está incompleto: verifica con 'pacman -Q qt6-base qt6-declarative'."
            hint "- Compilador viejo: La Base pide C++23; actualiza con 'sudo pacman -Syu'."
            hint "- Carpeta build de una configuración anterior: bórrala y reintenta:"
            hint "  rm -rf \"$PROJECT_DIR/build\""
            hint "El primer error de la salida de arriba es el que importa; los demás suelen ser consecuencia."
            ;;
        pruebas)
            hint "La compilación salió pero alguna prueba falló. Corre de nuevo con detalle:"
            hint "  ctest --test-dir \"$PROJECT_DIR/build\" --output-on-failure"
            hint "Si el fallo es de la base de datos, prueba con una temporal:"
            hint "  \"$PROJECT_DIR/build/la-base\" --database /tmp/dev.db --smoke-test"
            ;;
        *)
            hint "Revisa la salida de arriba y el registro en $LOG_FILE"
            ;;
    esac
}

resumen() {
    printf '\n%s===== Resumen =====%s\n' "$C_BOLD" "$C_OFF"
    local entrada estado descripcion
    for entrada in "${RESULTADOS[@]}"; do
        estado="${entrada%%|*}"; descripcion="${entrada#*|}"
        case "$estado" in
            OK)      printf '  %s[ OK ]%s    %s\n' "$C_OK" "$C_OFF" "$descripcion" ;;
            SALTADO) printf '  %s[SALTADO]%s %s\n' "$C_WARN" "$C_OFF" "$descripcion" ;;
            FALLÓ)   printf '  %s[FALLÓ]%s   %s\n' "$C_ERR" "$C_OFF" "$descripcion" ;;
        esac
    done
    hint "Registro completo: $LOG_FILE"
    hint "El script es idempotente: puedes volver a correrlo y solo hará lo que falte."
}

# ---------------------------------------------------------------------------
# Pasos
# ---------------------------------------------------------------------------
paso_paquetes() {
    # -Syu completo: en Arch no se deben hacer actualizaciones parciales.
    sudo pacman -Syu --needed "${PACKAGES[@]}"
}

GIT_NOMBRE=""
GIT_CORREO=""
paso_git_identidad() {
    local nombre_actual correo_actual
    nombre_actual="$(git config --global user.name || true)"
    correo_actual="$(git config --global user.email || true)"
    if [[ -n "$nombre_actual" && -n "$correo_actual" ]]; then
        info "Ya hay identidad configurada: $nombre_actual <$correo_actual>"
        local respuesta
        read -r -p "Enter = conservarla, c = cambiarla: " respuesta
        if [[ "${respuesta,,}" != "c" ]]; then
            GIT_NOMBRE="$nombre_actual"; GIT_CORREO="$correo_actual"
            git config --global init.defaultBranch main
            git config --global pull.rebase true
            return 0
        fi
    fi
    GIT_NOMBRE="$(preguntar 'Nombre para tus commits' "${nombre_actual:-voidSOLID-dev}")"
    while true; do
        GIT_CORREO="$(preguntar 'Correo para tus commits' "$correo_actual")"
        if [[ "$GIT_CORREO" == *@*.* ]]; then break; fi
        warn "Ese correo no parece válido: '$GIT_CORREO'"
    done
    git config --global user.name "$GIT_NOMBRE"
    git config --global user.email "$GIT_CORREO"
    git config --global init.defaultBranch main
    git config --global pull.rebase true
    info "Identidad guardada: $GIT_NOMBRE <$GIT_CORREO>"
}

paso_ssh() {
    if [[ -f "$SSH_KEY" ]]; then
        info "Ya existe una llave SSH en $SSH_KEY, la reutilizo."
    else
        local comentario="${GIT_CORREO:-$(git config --global user.email || echo voidSOLID-dev)}"
        mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
        info "Creando llave ed25519 (puedes ponerle contraseña o dejarla vacía con Enter)."
        ssh-keygen -t ed25519 -C "$comentario" -f "$SSH_KEY" || return 1
    fi
    printf '\n%sTu llave PÚBLICA (esta sí se comparte):%s\n' "$C_BOLD" "$C_OFF"
    cat "$SSH_KEY.pub"
    hint "Si aún no lo haces, agrégala en GitHub > Settings > SSH and GPG keys > New SSH key."
    read -r -p "Cuando esté agregada (o si ya estaba), pulsa Enter para probar la conexión: " _
    local salida
    # ssh -T a GitHub devuelve código 1 aun cuando autentica bien;
    # lo que importa es el mensaje de bienvenida.
    salida="$(ssh -T -o StrictHostKeyChecking=accept-new git@github.com 2>&1 || true)"
    printf '%s\n' "$salida"
    if [[ "$salida" == *"successfully authenticated"* ]]; then
        ok "GitHub reconoce la llave de esta máquina."
        return 0
    fi
    error "GitHub no aceptó la llave todavía."
    return 1
}

paso_clon() {
    if [[ -d "$PROJECT_DIR/.git" ]]; then
        info "El repositorio ya está clonado en $PROJECT_DIR; actualizo con pull."
        if [[ -n "$(git -C "$PROJECT_DIR" status --porcelain)" ]]; then
            warn "Hay cambios locales sin guardar; el pull puede fallar si chocan:"
            git -C "$PROJECT_DIR" status --short
        fi
        git -C "$PROJECT_DIR" pull --ff-only
        return $?
    fi
    if [[ -e "$PROJECT_DIR" && -n "$(ls -A "$PROJECT_DIR" 2>/dev/null)" ]]; then
        error "$PROJECT_DIR existe y no está vacío, pero no es un clon de Git."
        hint "Mueve o renombra esa carpeta, o corre el script con otra ruta:"
        hint "  LA_BASE_DIR=~/otra/ruta $0"
        return 1
    fi
    mkdir -p "$(dirname "$PROJECT_DIR")"
    git clone "$REPO_URL" "$PROJECT_DIR"
}

hay_codigo() { [[ -f "$PROJECT_DIR/CMakeLists.txt" ]]; }

paso_configurar() {
    cmake -S "$PROJECT_DIR" -B "$PROJECT_DIR/build" -G Ninja -DCMAKE_BUILD_TYPE=Debug
}

paso_compilar() {
    cmake --build "$PROJECT_DIR/build"
}

paso_pruebas() {
    ctest --test-dir "$PROJECT_DIR/build" --output-on-failure || return 1
    QT_QPA_PLATFORM=offscreen "$PROJECT_DIR/build/la-base" --smoke-test
}

# ---------------------------------------------------------------------------
# Programa principal
# ---------------------------------------------------------------------------
main() {
    printf '%s===== La Base: configuración para Arch Linux =====%s\n' "$C_BOLD" "$C_OFF"
    info "Fecha: $(date '+%Y-%m-%d %H:%M')  ·  Máquina: $(hostname)  ·  Usuario: ${USER:-$(id -un)}"
    info "Repositorio: $REPO_URL"
    info "Carpeta destino: $PROJECT_DIR"
    info "Registro: $LOG_FILE"
    hint "En cada paso: Enter = ejecutar, s = saltar, q = salir."
    hint "Si un paso falla, verás un diagnóstico y podrás reintentarlo con Enter."

    if [[ ! -t 0 ]]; then
        error "Este script es interactivo: córrelo directamente en una terminal,"
        hint "no con tuberías ni redirecciones, para poder confirmar cada paso."
        exit 1
    fi
    if [[ ! -f /etc/arch-release ]] || ! command -v pacman >/dev/null 2>&1; then
        error "Esto no parece Arch Linux (no encontré pacman)."
        hint "Este script es solo para Arch y derivadas con pacman."
        exit 1
    fi
    if [[ "$EUID" -eq 0 ]]; then
        warn "Estás corriendo como root. Mejor córrelo con tu usuario normal;"
        warn "el script pedirá sudo solo para instalar paquetes."
        local respuesta
        read -r -p "Enter = seguir de todos modos, q = salir: " respuesta
        [[ "${respuesta,,}" == "q" ]] && exit 0
    fi
    if ! getent hosts github.com >/dev/null 2>&1; then
        warn "No pude resolver github.com: puede que no haya internet o DNS."
        warn "Los pasos de paquetes, SSH y clonado probablemente fallen hasta que vuelva."
    fi

    read -r -p $'\nEnter = empezar, q = salir: ' respuesta
    [[ "${respuesta,,}" == "q" ]] && { info "Sin cambios. Hasta luego."; exit 0; }

    if confirmar_paso "1. Paquetes del sistema" \
        "Actualiza Arch e instala: ${PACKAGES[*]} (pedirá tu contraseña de sudo y confirmaciones de pacman)."; then
        ejecutar_paso paquetes "Paquetes del sistema" paso_paquetes
    fi

    if confirmar_paso "2. Identidad de Git" \
        "Configura user.name, user.email, rama inicial main y pull con rebase."; then
        ejecutar_paso git-identidad "Identidad de Git" paso_git_identidad
    fi

    if confirmar_paso "3. Llave SSH para GitHub" \
        "Crea una llave ed25519 si no existe, te muestra la pública para agregarla a GitHub y prueba la conexión."; then
        ejecutar_paso ssh "Llave SSH para GitHub" paso_ssh
    fi

    if confirmar_paso "4. Clonar o actualizar el repositorio" \
        "Clona $REPO_URL en $PROJECT_DIR, o hace pull si ya está clonado."; then
        ejecutar_paso clon "Clonar o actualizar el repositorio" paso_clon
    fi

    if hay_codigo; then
        if confirmar_paso "5. Configurar la compilación" \
            "CMake + Ninja, tipo Debug, en $PROJECT_DIR/build"; then
            ejecutar_paso configurar "Configurar la compilación" paso_configurar
        fi
        if confirmar_paso "6. Compilar La Base" \
            "Compila la aplicación y las pruebas (C++23, Qt 6/QML)."; then
            ejecutar_paso compilar "Compilar La Base" paso_compilar
        fi
        if confirmar_paso "7. Correr las pruebas" \
            "ctest más el smoke-test de la aplicación."; then
            ejecutar_paso pruebas "Correr las pruebas" paso_pruebas
        fi
    else
        warn "En $PROJECT_DIR todavía no está el código (falta CMakeLists.txt)."
        hint "Si el repositorio aún no tiene la subida completa, espera a que esté"
        hint "y vuelve a correr este script: hará pull y compilará."
        registrar "SALTADO" "Compilación y pruebas (aún no hay código en el clon)"
    fi

    resumen

    if [[ -x "$PROJECT_DIR/build/la-base" ]]; then
        printf '\n'
        local respuesta
        read -r -p "Enter = abrir La Base ahora, s = terminar: " respuesta
        if [[ "${respuesta,,}" != "s" ]]; then
            info "Abriendo La Base… (base de datos de desarrollo en /tmp/la-base-dev.db)"
            "$PROJECT_DIR/build/la-base" --database /tmp/la-base-dev.db
        fi
    fi
    ok "Listo. Para trabajar: cd \"$PROJECT_DIR\""
}

main "$@"
